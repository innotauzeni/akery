
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/currency.dart';
import '../../core/pricing.dart';
import '../../core/spacing.dart';
import '../../core/theme.dart';
import '../../models/product.dart';
import '../../providers/inventory_providers.dart';
import '../../providers/product_image_providers.dart';
import '../../providers/repositories.dart';
import '../../services/product_photo_service.dart';
import '../../widgets/inputs.dart';
import '../../widgets/product_thumb.dart';
import '../stock/pricing_calculator_screen.dart';

String _cap(String s) => s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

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
  late final _low = TextEditingController(text: '${widget.product?.lowStockLevel ?? 5}');
  late final _barcode = TextEditingController(text: widget.product?.barcode);
  late final _hs = TextEditingController(text: widget.product?.hsCode);
  late final _vat = TextEditingController(
      text: widget.product?.taxPercent == null
          ? ''
          : widget.product!.taxPercent!.toString().replaceAll(RegExp(r'\.0$'), ''));
  late final _packSize =
      TextEditingController(text: (widget.product?.hasPack ?? false) ? '${widget.product!.packSize}' : '');
  late final _packCost = TextEditingController(
      text: widget.product?.packCost == null ? '' : centsToText(widget.product!.packCost!));

  String? _category;
  late String _unit = widget.product?.unit ?? 'each';
  late bool _packMode = widget.product?.hasPack ?? false;
  late String _packName = widget.product?.packName ?? 'case';
  bool _qtyInPacks = false; // when creating: is "how many do you have" counted in packs?
  static const _other = '__other__';
  late bool _unitOther = !productUnits.contains(_unit);
  late bool _packOther = (widget.product?.hasPack ?? false) && !packNames.contains(_packName);
  late final _unitText = TextEditingController(text: _unitOther ? _unit : '');
  late final _packText = TextEditingController(text: _packOther ? _packName : '');
  bool _saving = false;

  Uint8List? _image;
  bool _imageChanged = false;
  bool _picking = false;

  bool get _editing => widget.product != null;

  @override
  void initState() {
    super.initState();
    _category = widget.product?.category;
    _packSize.addListener(_recalcCost);
    _packCost.addListener(_recalcCost);
    final id = widget.product?.id;
    if (id != null) {
      ref.read(productImageProvider(id).future).then((b) {
        if (mounted && !_imageChanged) setState(() => _image = b);
      });
    }
  }

  @override
  void dispose() {
    _packSize.removeListener(_recalcCost);
    _packCost.removeListener(_recalcCost);
    for (final c in [_name, _variant, _cost, _price, _qty, _low, _barcode, _hs, _vat, _packSize, _packCost, _unitText, _packText]) {
      c.dispose();
    }
    super.dispose();
  }

  int get _size => int.tryParse(_packSize.text.trim()) ?? 0;

  Future<void> _openPricing() async {
    final packCost = Money.parse(_packCost.text);
    final useP = _packMode && _size >= 2 && packCost != null;
    final chosen = await Navigator.push<int>(
      context,
      MaterialPageRoute(
        builder: (_) => PricingCalculatorScreen(
          initialQty: useP ? _size : 1,
          initialTotalCostCents: useP ? packCost : (Money.parse(_cost.text) ?? 0),
          productName: _name.text.trim().isEmpty ? null : _name.text.trim(),
          returnPrice: true,
        ),
      ),
    );
    if (chosen != null && mounted) {
      setState(() => _price.text = centsToText(chosen));
    }
  }

  /// Cost of one item = cost of one pack / items in the pack. No dividing by hand.
  void _recalcCost() {
    if (!_packMode) return;
    final pc = Money.parse(_packCost.text);
    if (pc == null || _size < 2) return;
    final each = centsToText(Product.costEach(pc, _size));
    if (_cost.text != each) {
      _cost.text = each;
    }
    if (mounted) setState(() {});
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

  // ---- photo ----

  Future<void> _pickPhoto(ImageSource source) async {
    setState(() => _picking = true);
    try {
      final bytes = await ref.read(productPhotoServiceProvider).pick(source);
      if (bytes != null && mounted) {
        setState(() {
          _image = bytes;
          _imageChanged = true;
        });
      }
    } on PhotoTooLargeException catch (e) {
      if (mounted) _msg(e.message);
    } catch (_) {
      if (mounted) _msg('Could not open the ${source == ImageSource.camera ? 'camera' : 'gallery'}.');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _photoMenu() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(ctx, 'camera')),
          ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(ctx, 'gallery')),
          if (_image != null)
            ListTile(
                leading: const Icon(Icons.delete_outline, color: Brand.danger),
                title: const Text('Remove photo'),
                onTap: () => Navigator.pop(ctx, 'remove')),
        ]),
      ),
    );
    if (choice == 'camera') {
      await _pickPhoto(ImageSource.camera);
    } else if (choice == 'gallery') {
      await _pickPhoto(ImageSource.gallery);
    } else if (choice == 'remove') {
      setState(() {
        _image = null;
        _imageChanged = true;
      });
    }
  }

  void _msg(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  // ---- save / delete ----

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_category == null) {
      _msg('Please choose a category');
      return;
    }
    setState(() => _saving = true);
    final now = DateTime.now();
    final repo = ref.read(productRepoProvider);
    final old = widget.product;

    final size = _packMode ? _size : 1;
    final packCost = _packMode ? Money.parse(_packCost.text) : null;
    var qty = old?.quantityInStock ?? 0;
    if (!_editing) {
      final typed = int.tryParse(_qty.text) ?? 0;
      qty = (_packMode && _qtyInPacks) ? typed * size : typed;
    }

    final p = Product(
      id: old?.id,
      name: _name.text.trim(),
      category: _category!,
      sizeOrVariant: _variant.text.trim().isEmpty ? null : _variant.text.trim(),
      costPrice: Money.parse(_cost.text) ?? 0,
      sellingPrice: Money.parse(_price.text) ?? 0,
      quantityInStock: qty,
      lowStockLevel: int.parse(_low.text),
      barcode: _barcode.text.trim().isEmpty ? null : _barcode.text.trim(),
      createdAt: old?.createdAt ?? now,
      updatedAt: now,
      hsCode: _hs.text.trim().isEmpty ? null : _hs.text.trim(),
      taxPercent: double.tryParse(_vat.text.trim().replaceAll(',', '.')),
      fiscalSyncedAt: old?.fiscalSyncedAt,
      unit: _unit,
      packName: _packMode ? _packName : null,
      packSize: size,
      packCost: packCost,
    );
    Product saved = p;
    if (_editing) {
      await repo.update(p);
    } else {
      final id = await repo.insert(p);
      saved = (await repo.getById(id)) ?? p;
    }
    // photo
    final id = saved.id;
    if (id != null && _imageChanged) {
      final images = ref.read(productImageRepoProvider);
      if (_image == null) {
        await images.remove(id);
      } else {
        await images.set(id, _image!);
      }
      ref.invalidate(productImageProvider(id));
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
      ref.invalidate(productImageProvider(widget.product!.id!));
      refreshInventory(ref);
      if (mounted) Navigator.popUntil(context, (r) => r.isFirst);
    } catch (_) {
      if (!mounted) return;
      _msg('This product already has sales, so it cannot be deleted. Set its stock to 0 instead.');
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
    // wording: "each item" for the default unit, otherwise the unit itself ("each bottle")
    final one = _unit == 'each' ? 'item' : _unit;
    String many(int n) => _unit == 'each' ? (n == 1 ? 'item' : 'items') : pluralize(_unit, n);
    final sym = Money.symbol;

    return Scaffold(
      appBar: AppBar(
        title: Text(_editing ? 'Edit product' : 'New product'),
        actions: [
          if (_editing)
            IconButton(tooltip: 'Delete', onPressed: _delete, icon: const Icon(Icons.delete_outline)),
        ],
      ),
      body: ContentWidth(
        child: Form(
          key: _form,
          child: ListView(
            padding: context.pagePadding,
            children: [
              // ---- photo ----
              Row(children: [
                InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: _picking ? null : _photoMenu,
                  child: Stack(alignment: Alignment.center, children: [
                    ThumbBox(bytes: _image, size: 96, label: _name.text),
                    if (_picking) const CircularProgressIndicator(strokeWidth: 3),
                  ]),
                ),
                SizedBox(width: context.gapMd),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Photo (optional)', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    SizedBox(height: context.gapXs),
                    Text('Shown in your lists. It is made small automatically.',
                        style: Theme.of(context).textTheme.bodySmall),
                    SizedBox(height: context.gapSm),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
                      onPressed: _picking ? null : _photoMenu,
                      icon: const Icon(Icons.add_a_photo_outlined, size: 18),
                      label: Text(_image == null ? 'Add photo' : 'Change photo'),
                    ),
                  ]),
                ),
              ]),
              gap,
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                onChanged: (_) => setState(() {}),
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

              // ---- unit & packs ----
              Card(
                child: Padding(
                  padding: EdgeInsets.all(context.gapMd),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text('How you count and buy it',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                    SizedBox(height: context.gapSm),
                    DropdownButtonFormField<String>(
                      key: ValueKey('unit$_unit$_unitOther'),
                      initialValue: _unitOther ? _other : (productUnits.contains(_unit) ? _unit : null),
                      decoration: const InputDecoration(
                          labelText: 'One item is counted in', helperText: 'Stock and prices are per item'),
                      items: [
                        for (final u in productUnits) DropdownMenuItem(value: u, child: Text(_cap(u))),
                        const DropdownMenuItem(value: _other, child: Text('Other...')),
                      ],
                      onChanged: (v) => setState(() {
                        if (v == _other) {
                          _unitOther = true;
                          final t = _unitText.text.trim().toLowerCase();
                          if (t.isNotEmpty) _unit = t;
                        } else {
                          _unitOther = false;
                          _unit = v ?? 'each';
                        }
                      }),
                    ),
                    if (_unitOther) ...[
                      SizedBox(height: context.gapSm),
                      TextFormField(
                        controller: _unitText,
                        maxLength: 20,
                        textCapitalization: TextCapitalization.none,
                        decoration: const InputDecoration(
                            labelText: 'Type the unit', hintText: 'e.g. slab, sheet, bunch, portion', counterText: ''),
                        onChanged: (v) {
                          final t = v.trim().toLowerCase();
                          setState(() => _unit = t.isEmpty ? 'each' : t);
                        },
                        validator: (v) => _unitOther && (v == null || v.trim().isEmpty) ? 'Type the unit' : null,
                      ),
                    ],
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _packMode,
                      onChanged: (v) => setState(() {
                        _packMode = v;
                        if (!v) _qtyInPacks = false;
                        if (v) _recalcCost();
                      }),
                      title: const Text('I buy it in packs'),
                      subtitle: const Text('A case, carton or box with several items inside'),
                    ),
                    if (_packMode) ...[
                      DropdownButtonFormField<String>(
                        key: ValueKey('pack$_packName$_packOther'),
                        initialValue: _packOther ? _other : (packNames.contains(_packName) ? _packName : null),
                        decoration: const InputDecoration(labelText: 'The pack is called'),
                        items: [
                          for (final n in packNames) DropdownMenuItem(value: n, child: Text(_cap(n))),
                          const DropdownMenuItem(value: _other, child: Text('Other...')),
                        ],
                        onChanged: (v) => setState(() {
                          if (v == _other) {
                            _packOther = true;
                            final t = _packText.text.trim().toLowerCase();
                            if (t.isNotEmpty) _packName = t;
                          } else {
                            _packOther = false;
                            _packName = v ?? 'case';
                          }
                        }),
                      ),
                      if (_packOther) ...[
                        SizedBox(height: context.gapSm),
                        TextFormField(
                          controller: _packText,
                          maxLength: 20,
                          decoration: const InputDecoration(
                              labelText: 'Type what the pack is called', hintText: 'e.g. slab, sleeve, layer', counterText: ''),
                          onChanged: (v) {
                            final t = v.trim().toLowerCase();
                            setState(() => _packName = t.isEmpty ? 'pack' : t);
                          },
                          validator: (v) => _packOther && _packMode && (v == null || v.trim().isEmpty) ? 'Type the name' : null,
                        ),
                      ],
                      gap,
                      IntField(
                        controller: _packSize,
                        label: 'How many items in one $_packName?',
                        helper: 'e.g. 12',
                        min: 2,
                      ),
                      gap,
                      MoneyField(controller: _packCost, label: 'What one $_packName costs you'),
                      SizedBox(height: context.gapSm),
                      Container(
                        padding: EdgeInsets.all(context.gapSm * 1.5),
                        decoration: BoxDecoration(
                            color: Brand.purple.withValues(alpha: 0.07), borderRadius: BorderRadius.circular(12)),
                        child: Text(
                          _size >= 2 && Money.parse(_packCost.text) != null
                              ? 'That is $sym${centsToText(cost)} for each $one. The app works it out for you.'
                              : 'Enter the items in a $_packName and its cost: the cost of each item is worked out for you.',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ]),
                ),
              ),
              gap,

              // ---- prices ----
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _cost,
                      readOnly: _packMode,
                      onChanged: (_) => setState(() {}),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                      decoration: InputDecoration(
                        labelText: 'Cost price (each)',
                        prefixText: '$sym ',
                        helperText: _packMode ? 'From the $_packName cost' : null,
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Required'
                          : (Money.parse(v) == null ? 'Enter a number' : null),
                    ),
                  ),
                  SizedBox(width: context.gapMd),
                  Expanded(
                      child: MoneyField(
                          controller: _price, label: 'Selling price (each)', onChanged: (_) => setState(() {}))),
                ],
              ),
              if (price > 0)
                Padding(
                  padding: EdgeInsets.only(top: context.gapSm),
                  child: Text(
                    profit >= 0
                        ? 'Profit on each $one: ${Money.format(profit)}'
                        : 'Selling below cost: ${Money.format(profit)} on each $one',
                    style: TextStyle(color: profit >= 0 ? Brand.ok : Brand.danger, fontWeight: FontWeight.w600),
                  ),
                ),
              if ((Money.parse(_cost.text) ?? 0) > 0)
                Builder(builder: (context) {
                  final calc = PricingCalc(qty: 1, totalCostCents: Money.parse(_cost.text)!);
                  final current = Money.parse(_price.text);
                  return Card(
                    margin: EdgeInsets.only(top: context.gapSm),
                    child: Padding(
                      padding: EdgeInsets.all(context.gapSm),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Suggested selling price',
                            style: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800)),
                        Text(
                          'Tap one to use it. You can still type your own price above.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        SizedBox(height: context.gapXs),
                        Wrap(spacing: context.gapSm, runSpacing: context.gapXs, children: [
                          for (final o in calc.standardOptions())
                            ChoiceChip(
                              label: Text('${Money.format(o.priceCents)}  •  ${o.marginPct.round()}% profit'),
                              selected: current == o.priceCents,
                              onSelected: (_) => setState(() => _price.text = centsToText(o.priceCents)),
                            ),
                        ]),
                      ]),
                    ),
                  );
                }),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _openPricing,
                  icon: const Icon(Icons.calculate_outlined),
                  label: const Text('Help me price this'),
                ),
              ),
              gap,

              // ---- stock ----
              if (_editing)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.inventory_2_outlined),
                    title: Text('In stock: ${widget.product!.quantityInStock} ${many(widget.product!.quantityInStock)}'
                        '${widget.product!.hasPack ? '  (${widget.product!.stockAsPacks()})' : ''}'),
                    subtitle: const Text('To change stock use Restock, Remove or Stock take.'),
                  ),
                )
              else ...[
                if (_packMode && _size >= 2)
                  Padding(
                    padding: EdgeInsets.only(bottom: context.gapSm),
                    child: Wrap(spacing: context.gapSm, children: [
                      ChoiceChip(
                          label: Text('Count in ${_unit}s'),
                          selected: !_qtyInPacks,
                          onSelected: (_) => setState(() => _qtyInPacks = false)),
                      ChoiceChip(
                          label: Text('Count in ${_packName}s'),
                          selected: _qtyInPacks,
                          onSelected: (_) => setState(() => _qtyInPacks = true)),
                    ]),
                  ),
                IntField(
                  controller: _qty,
                  onChanged: (_) => setState(() {}),
                  label: _packMode && _qtyInPacks ? 'How many ${_packName}s do you have now?' : 'How many do you have now?',
                  helper: _packMode && _qtyInPacks && _size >= 2
                      ? '= ${(int.tryParse(_qty.text) ?? 0) * _size} ${many((int.tryParse(_qty.text) ?? 0) * _size)} in total'
                      : 'e.g. type 20 if you have 20 of these. You can add more later.',
                ),
              ],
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
                    childrenPadding: EdgeInsets.fromLTRB(context.gapMd, 0, context.gapMd, context.gapMd),
                    title: const Text('Tax & fiscal (optional)', style: TextStyle(fontWeight: FontWeight.w700)),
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
