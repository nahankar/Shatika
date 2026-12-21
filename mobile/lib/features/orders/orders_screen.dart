import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/widgets.dart';
import 'order_models.dart';
import 'order_repository.dart';

class OrdersScreen extends ConsumerWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orders = ref.watch(ordersProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('My orders')),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(ordersProvider.future),
        child: AsyncBody<List<Order>>(
          value: orders,
          onRetry: () => ref.invalidate(ordersProvider),
          builder: (list) {
            if (list.isEmpty) {
              return ListView(children: const [
                SizedBox(height: 120),
                Center(child: Text('No orders yet')),
              ]);
            }
            return ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: list.length,
              itemBuilder: (_, i) => _OrderCard(order: list[i]),
            );
          },
        ),
      ),
    );
  }
}

class _OrderCard extends ConsumerWidget {
  const _OrderCard({required this.order});
  final Order order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final date = order.createdAt == null
        ? ''
        : DateFormat('d MMM yyyy').format(order.createdAt!);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('#${order.shortId}',
                    style: Theme.of(context).textTheme.titleMedium),
                const Spacer(),
                Chip(
                  label: Text(order.status),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            Text('$date - ${order.paymentMethod}'),
            const Divider(),
            for (final item in order.items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    SizedBox(
                        width: 48,
                        height: 48,
                        child: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: NetImage(item.image))),
                    const SizedBox(width: 10),
                    Expanded(
                        child: Text('${item.name} x${item.quantity}',
                            maxLines: 2, overflow: TextOverflow.ellipsis)),
                    Text(rupees(item.price * item.quantity)),
                  ],
                ),
              ),
            const Divider(),
            Row(
              children: [
                Text('Total ${rupees(order.total)}',
                    style: Theme.of(context).textTheme.titleSmall),
                const Spacer(),
                if (order.canCancel)
                  TextButton(
                    onPressed: () async {
                      try {
                        await ref.read(orderRepositoryProvider).cancel(order.id);
                        ref.invalidate(ordersProvider);
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(toApiException(e).message)));
                        }
                      }
                    },
                    child: const Text('Cancel order'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
