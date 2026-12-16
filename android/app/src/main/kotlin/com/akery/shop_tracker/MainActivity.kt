package com.akery.shop_tracker

import android.content.ContentResolver
import android.content.Intent
import android.net.Uri
import android.provider.DocumentsContract
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import kotlin.concurrent.thread

/// Lets the app write its backup / CSV files into a folder the user picked (Storage Access
/// Framework), creating "<Shop name>" sub-folders there. No storage permission is needed.
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "akery/storage")
            .setMethodCallHandler { call, result ->
                if (call.method != "writeFilesToTree") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val tree = Uri.parse(call.argument<String>("tree")!!)
                val folders = call.argument<List<String>>("folders") ?: emptyList()
                val files = call.argument<List<Map<String, String>>>("files") ?: emptyList()
                thread {
                    try {
                        val resolver = contentResolver
                        try {
                            resolver.takePersistableUriPermission(
                                tree,
                                Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
                            )
                        } catch (_: Exception) {
                            // not always possible; the grant from the picker is still valid for now
                        }
                        var parent = DocumentsContract.buildDocumentUriUsingTree(
                            tree, DocumentsContract.getTreeDocumentId(tree)
                        )
                        for (name in folders) parent = findOrCreateFolder(resolver, tree, parent, name)
                        var written = 0
                        for (f in files) {
                            val src = File(f["path"]!!)
                            val doc = DocumentsContract.createDocument(
                                resolver, parent, f["mime"] ?: "application/octet-stream", f["name"]!!
                            ) ?: throw IllegalStateException("Could not create ${f["name"]}")
                            resolver.openOutputStream(doc)!!.use { out ->
                                src.inputStream().use { it.copyTo(out) }
                            }
                            written++
                        }
                        runOnUiThread { result.success(written) }
                    } catch (e: Exception) {
                        runOnUiThread { result.error("WRITE_FAILED", e.message, null) }
                    }
                }
            }
    }

    private fun findOrCreateFolder(resolver: ContentResolver, tree: Uri, parent: Uri, name: String): Uri {
        val parentId = DocumentsContract.getDocumentId(parent)
        val children = DocumentsContract.buildChildDocumentsUriUsingTree(tree, parentId)
        resolver.query(
            children,
            arrayOf(
                DocumentsContract.Document.COLUMN_DOCUMENT_ID,
                DocumentsContract.Document.COLUMN_DISPLAY_NAME,
                DocumentsContract.Document.COLUMN_MIME_TYPE
            ),
            null, null, null
        )?.use { c ->
            while (c.moveToNext()) {
                if (c.getString(1) == name && c.getString(2) == DocumentsContract.Document.MIME_TYPE_DIR) {
                    return DocumentsContract.buildDocumentUriUsingTree(tree, c.getString(0))
                }
            }
        }
        return DocumentsContract.createDocument(
            resolver, parent, DocumentsContract.Document.MIME_TYPE_DIR, name
        ) ?: throw IllegalStateException("Could not create folder $name")
    }
}
