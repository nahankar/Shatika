import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/widgets.dart';
import '../cart/cart_controller.dart';
import 'order_models.dart';
import 'order_repository.dart';

class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _line1 = TextEditingController();
  final _line2 = TextEditingController();
  final _city = TextEditingController();
  final _state = TextEditingController();
  final _pin = TextEditingController();
  final _notes = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _phone, _line1, _line2, _city, _state, _pin, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _required(String? v) => (v == null || v.trim().isEmpty) ? 'Required' : null;

  Future<void> _place() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final order = await ref.read(orderRepositoryProvider).place(
            ShippingAddress(
              fullName: _name.text.trim(),
              phone: _phone.text.trim(),
              line1: _line1.text.trim(),
              line2: _line2.text.trim(),
              city: _city.text.trim(),
              state: _state.text.trim(),
              pincode: _pin.text.trim(),
            ),
            notes: _notes.text.trim(),
          );
      ref.invalidate(cartControllerProvider);
      ref.invalidate(ordersProvider);
      if (mounted) context.go('/orders/placed/${order.shortId}');
    } catch (e) {
      if (mounted) setState(() => _error = toApiException(e).message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(cartControllerProvider).value ?? const [];
    final total = items.fold<double>(0, (s, i) => s + i.lineTotal);
    Widget field(TextEditingController c, String label,
        {String? Function(String?)? validator,
        TextInputType? type,
        List<TextInputFormatter>? formatters,
        int? maxLength}) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: c,
          keyboardType: type,
          inputFormatters: formatters,
          maxLength: maxLength,
          decoration: InputDecoration(labelText: label, counterText: ''),
          validator: validator,
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Delivery address', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            field(_name, 'Full name', validator: _required),
            field(_phone, '10-digit mobile number',
                type: TextInputType.phone,
                maxLength: 10,
                formatters: [FilteringTextInputFormatter.digitsOnly],
                validator: (v) => (v == null || v.length != 10) ? 'Enter 10 digits' : null),
            field(_line1, 'Address line 1', validator: _required),
            field(_line2, 'Address line 2 (optional)'),
            field(_city, 'City', validator: _required),
            field(_state, 'State', validator: _required),
            field(_pin, 'Pincode',
                type: TextInputType.number,
                maxLength: 6,
                formatters: [FilteringTextInputFormatter.digitsOnly],
                validator: (v) => (v == null || v.length != 6) ? 'Enter 6 digits' : null),
            field(_notes, 'Delivery notes (optional)'),
            const Divider(),
            const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.payments_outlined),
              title: Text('Cash on Delivery'),
              subtitle: Text('Pay when your order arrives'),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Order total', style: Theme.of(context).textTheme.titleMedium),
                Text(rupees(total), style: Theme.of(context).textTheme.titleMedium),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: (_busy || items.isEmpty) ? null : _place,
              child: _busy
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Place order'),
            ),
          ],
        ),
      ),
    );
  }
}

class OrderPlacedScreen extends StatelessWidget {
  const OrderPlacedScreen({super.key, required this.shortId});
  final String shortId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.check_circle, size: 72, color: Theme.of(context).colorScheme.primary),
                const SizedBox(height: 16),
                Text('Order placed', style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 8),
                Text('Order #$shortId. Pay cash when it is delivered.'),
                const SizedBox(height: 24),
                FilledButton(
                    onPressed: () => context.go('/orders'),
                    child: const Text('View my orders')),
                TextButton(
                    onPressed: () => context.go('/products'),
                    child: const Text('Continue shopping')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
