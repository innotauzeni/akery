import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/currency.dart';
import '../../core/spacing.dart';
import '../../core/theme.dart';
import '../../models/product.dart';
import '../../providers/inventory_providers.dart';
import '../../providers/repositories.dart';
import '../../widgets/inputs.dart';

/// Add or edit a product. Pops with the saved [Product] (so pickers can use it).
class ProductFormScreen extends ConsumerStatefulWidget {
  const ProductFormScreen({super.key, this.product});
  final Product? product;

  @override
  ConsumerState<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends ConsumerState<ProductFormScreen> {
  static const _newCategory = '__new__';
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.product?.name);
  late final _variant = TextEditingController(text: widget.product?.sizeOrVariant);
  late final _cost = TextEditingController(
      text: widget.product == null ? '' : centsToText(widget.product!.costPrice));
  late final _price = TextEditingController(
      text: widget.product == null ? '' : centsToText(widget.product!.sellingPrice));
  late final _qty = TextEditingController(text: '0');
  late final _low =
      TextEditingController(text: '${widget.product?.lowStockLevel ?? 5}');
  late final _barcode = TextEditingController(text: widget.product?.barcode);
  late final _hs = TextEditingController(text: widget.product?.hsCode);
  late final _vat = TextEditingController(
      text: widget.product?.taxPercent == null
          ? ''
          : widget.product!.taxPercent!.toString().replaceAll(RegExp(r'\.0$'), ''));
  String? _category;
  bool _saving = false;

  bool get _editing => widget.product != null;

  @override
  void initState() {
    super.initState();
    _category = widget.product?.category;
  }

  @override
  void dispose() {
    for (final c in [_name, _variant, _cost, _price, _qty, _low, _barcode, _hs, _vat]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _addCategory() async {
    final c = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('New category'),
        content: TextField(
            controller: c,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Category name')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(88, 44)),
              onPressed: () => Navigator.pop(context, c.text),
              child: const Text('Add')),
        ],
      ),
    );
    disposeAfterRoute([c]);
    if (name == null || name.trim().isEmpty) return;
    final saved = await addCategory(ref, name);
    if (mounted) setState(() => _category = saved);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_category == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Please choose a category')));
      return;
    }
    setState(() => _saving = true);
    final now = DateTime.now();
    final repo = ref.read(productRepoProvider);
    final old = widget.product;
    final p = Product(
      id: old?.id,
      name: _name.text.trim(),
      category: _category!,
      sizeOrVariant: _variant.text.trim().isEmpty ? null : _variant.text.trim(),
      costPrice: Money.parse(_cost.text) ?? 0,
      sellingPrice: Money.parse(_price.text) ?? 0,
      quantityInStock: _editing ? old!.quantityInStock : int.parse(_qty.text),
      lowStockLevel: int.parse(_low.text),
      barcode: _barcode.text.trim().isEmpty ? null : _barcode.text.trim(),
      createdAt: old?.createdAt ?? now,
      updatedAt: now,
      hsCode: _hs.text.trim().isEmpty ? null : _hs.text.trim(),
      taxPercent: double.tryParse(_vat.text.trim().replaceAll(',', '.')),
      fiscalSyncedAt: old?.fiscalSyncedAt,
    );
    Product saved = p;
    if (_editing) {
      await repo.update(p);
    } else {
      final id = await repo.insert(p);
      saved = (await repo.getById(id)) ?? p;
    }
    refreshInventory(ref);
    if (mounted) Navigator.pop(context, saved);
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete product?'),
        content: Text('Delete "${widget.product!.name}"? This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete', style: TextStyle(color: Brand.danger))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(productRepoProvider).delete(widget.product!.id!);
      refreshInventory(ref);
      if (mounted) Navigator.popUntil(context, (r) => r.isFirst);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('This product already has sales, so it cannot be deleted. '
              'Set its stock to 0 instead.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(categoriesProvider).valueOrNull ?? const <String>[];
    final items = {...categories, ?_category}.toList();
    final cost = Money.parse(_cost.text) ?? 0;
    final price = Money.parse(_price.text) ?? 0;
    final profit = price - cost;
    final gap = SizedBox(height: context.gapMd);

    return Scaffold(
      appBar: AppBar(
        title: Text(_editing ? 'Edit product' : 'New product'),
        actions: [
          if (_editing)
            IconButton(
                tooltip: 'Delete', onPressed: _delete, icon: const Icon(Icons.delete_outline)),
        ],
      ),
      body: ContentWidth(
        child: Form(
          key: _form,
          child: ListView(
            padding: context.pagePadding,
            children: [
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Product name', hintText: 'e.g. Roll-on'),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              gap,
              DropdownButtonFormField<String>(
                key: ValueKey(items.length.toString() + (_category ?? '')),
                initialValue: _category,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Category'),
                items: [
                  for (final c in items) DropdownMenuItem(value: c, child: Text(c)),
                  const DropdownMenuItem(
                      value: _newCategory,
                      child: Text('+ New category…', style: TextStyle(color: Brand.purple))),
                ],
                onChanged: (v) {
                  if (v == _newCategory) {
                    _addCategory();
                  } else {
                    setState(() => _category = v);
                  }
                },
              ),
              gap,
              TextFormField(
                controller: _variant,
                decoration: const InputDecoration(
                    labelText: 'Size / variant (optional)', hintText: 'e.g. 50ml, Large, Blue'),
              ),
              gap,
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                      child: MoneyField(
                          controller: _cost, label: 'Cost price', onChanged: (_) => setState(() {}))),
                  SizedBox(width: context.gapMd),
                  Expanded(
                      child: MoneyField(
                          controller: _price, label: 'Selling price', onChanged: (_) => setState(() {}))),
                ],
              ),
              if (price > 0)
                Padding(
                  padding: EdgeInsets.only(top: context.gapSm),
                  child: Text(
                    profit >= 0
                        ? 'Profit per item: ${Money.format(profit)}'
                        : 'Selling below cost: ${Money.format(profit)} per item',
                    style: TextStyle(
                        color: profit >= 0 ? Brand.ok : Brand.danger, fontWeight: FontWeight.w600),
                  ),
                ),
              gap,
              if (_editing)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.inventory_2_outlined),
                    title: Text('In stock: ${widget.product!.quantityInStock}'),
                    subtitle: const Text('To change stock use Restock, Adjust or Stock take.'),
                  ),
                )
              else
                IntField(
                  controller: _qty,
                  label: 'How many do you have now?',
                  helper: 'e.g. type 20 if you have 20 of these. You can add more later.',
                ),
              gap,
              IntField(
                controller: _low,
                label: 'Low-stock warning level',
                helper: 'You will be warned when stock falls to this number.',
              ),
              gap,
              TextFormField(
                controller: _barcode,
                decoration: const InputDecoration(labelText: 'Barcode (optional)'),
              ),
              gap,
              Card(
                child: Theme(
                  data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    initiallyExpanded: _hs.text.isNotEmpty || _vat.text.isNotEmpty,
                    tilePadding: EdgeInsets.symmetric(horizontal: context.gapMd),
                    childrenPadding: EdgeInsets.fromLTRB(
                        context.gapMd, 0, context.gapMd, context.gapMd),
                    title: const Text('Tax & fiscal (optional)',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: const Text('Only needed if you use Fiscal (ZIMRA)'),
                    children: [
                      TextFormField(
                        controller: _hs,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        maxLength: 8,
                        decoration: const InputDecoration(
                            labelText: 'HS code',
                            helperText: '4, 6 or 8 digits (ZIMRA tariff code)',
                            counterText: ''),
                        validator: (v) => (v == null || v.trim().isEmpty || Product.isValidHsCode(v))
                            ? null
                            : 'An HS code has 4, 6 or 8 digits',
                      ),
                      gap,
                      TextFormField(
                        controller: _vat,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                            labelText: 'VAT %',
                            helperText: 'e.g. 15, or 0 if zero-rated. Leave empty if unknown',
                            suffixText: '%'),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) return null;
                          final n = double.tryParse(v.trim().replaceAll(',', '.'));
                          return (n == null || n < 0 || n > 100) ? 'Enter 0 to 100' : null;
                        },
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: context.gapLg),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.check),
                label: Text(_editing ? 'Save changes' : 'Save product'),
              ),
              SizedBox(height: context.gapLg),
            ],
          ),
        ),
      ),
    );
  }
}
