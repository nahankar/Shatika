import { Request, Response } from 'express';
import User from '../models/User';
import Product from '../models/Product';
import Order, { IOrderItem } from '../models/Order';
import { catchAsync } from '../utils/catchAsync';
import { Types } from 'mongoose';

const REQUIRED_ADDRESS_FIELDS = ['fullName', 'phone', 'line1', 'city', 'state', 'pincode'] as const;
const STATUSES = ['placed', 'confirmed', 'shipped', 'delivered', 'cancelled'];

// POST /api/orders  - place a Cash on Delivery order from the caller's server-side cart.
// Prices are always read from the Product collection, never from the client.
export const createOrder = catchAsync(async (req: Request, res: Response) => {
  const { shippingAddress, notes } = req.body;

  if (!shippingAddress || typeof shippingAddress !== 'object') {
    return res.status(400).json({ success: false, message: 'Shipping address is required' });
  }
  for (const field of REQUIRED_ADDRESS_FIELDS) {
    const value = shippingAddress[field];
    if (typeof value !== 'string' || !value.trim()) {
      return res.status(400).json({ success: false, message: `Shipping address: ${field} is required` });
    }
  }
  if (!/^\d{10}$/.test(shippingAddress.phone.trim())) {
    return res.status(400).json({ success: false, message: 'Phone must be a 10-digit number' });
  }
  if (!/^\d{6}$/.test(shippingAddress.pincode.trim())) {
    return res.status(400).json({ success: false, message: 'Pincode must be 6 digits' });
  }

  const user = await User.findById(req.user._id);
  if (!user) {
    return res.status(404).json({ success: false, message: 'User not found' });
  }
  if (user.cart.length === 0) {
    return res.status(400).json({ success: false, message: 'Your cart is empty' });
  }

  const products = await Product.find({ _id: { $in: user.cart.map((c) => c.product) } });
  const byId = new Map(products.map((p) => [String(p._id), p]));

  const items: IOrderItem[] = [];
  for (const cartItem of user.cart) {
    const product = byId.get(cartItem.product.toString());
    if (!product || !product.isActive) {
      return res.status(400).json({
        success: false,
        message: 'Some items in your cart are no longer available. Please remove them and try again.',
      });
    }
    items.push({
      product: product._id as Types.ObjectId,
      name: product.name,
      image: product.images?.[0],
      price: product.price,
      quantity: cartItem.quantity,
      size: cartItem.size,
      color: cartItem.color,
    });
  }

  const subtotal = items.reduce((sum, i) => sum + i.price * i.quantity, 0);

  const order = await Order.create({
    user: user._id,
    items,
    shippingAddress: {
      fullName: shippingAddress.fullName.trim(),
      phone: shippingAddress.phone.trim(),
      line1: shippingAddress.line1.trim(),
      line2: typeof shippingAddress.line2 === 'string' ? shippingAddress.line2.trim() : undefined,
      city: shippingAddress.city.trim(),
      state: shippingAddress.state.trim(),
      pincode: shippingAddress.pincode.trim(),
    },
    paymentMethod: 'COD',
    status: 'placed',
    subtotal,
    total: subtotal, // no shipping/tax rules exist yet
    notes: typeof notes === 'string' ? notes.trim() : undefined,
  });

  user.cart = [];
  await user.save();

  return res.status(201).json({ success: true, data: order });
});

// GET /api/orders  - the caller's orders, newest first
export const getMyOrders = catchAsync(async (req: Request, res: Response) => {
  const orders = await Order.find({ user: req.user._id }).sort({ createdAt: -1 });
  return res.status(200).json({ success: true, count: orders.length, data: orders });
});

// GET /api/orders/:id  - owner or admin
export const getOrder = catchAsync(async (req: Request, res: Response) => {
  const order = await Order.findById(req.params.id);
  if (!order) {
    return res.status(404).json({ success: false, message: 'Order not found' });
  }
  if (order.user.toString() !== req.user._id.toString() && req.user.role !== 'admin') {
    return res.status(403).json({ success: false, message: 'Not authorized to view this order' });
  }
  return res.status(200).json({ success: true, data: order });
});

// PATCH /api/orders/:id/cancel  - owner may cancel while still 'placed'
export const cancelOrder = catchAsync(async (req: Request, res: Response) => {
  const order = await Order.findById(req.params.id);
  if (!order) {
    return res.status(404).json({ success: false, message: 'Order not found' });
  }
  if (order.user.toString() !== req.user._id.toString()) {
    return res.status(403).json({ success: false, message: 'Not authorized to cancel this order' });
  }
  if (order.status !== 'placed') {
    return res.status(400).json({ success: false, message: `Order is already ${order.status} and can no longer be cancelled` });
  }
  order.status = 'cancelled';
  await order.save();
  return res.status(200).json({ success: true, data: order });
});

// GET /api/orders/admin/all  - admin only
export const getAllOrders = catchAsync(async (_req: Request, res: Response) => {
  const orders = await Order.find().sort({ createdAt: -1 }).populate('user', 'name email');
  return res.status(200).json({ success: true, count: orders.length, data: orders });
});

// PATCH /api/orders/:id/status  - admin only
export const updateOrderStatus = catchAsync(async (req: Request, res: Response) => {
  const { status } = req.body;
  if (!STATUSES.includes(status)) {
    return res.status(400).json({ success: false, message: `Status must be one of: ${STATUSES.join(', ')}` });
  }
  const order = await Order.findByIdAndUpdate(req.params.id, { status }, { new: true });
  if (!order) {
    return res.status(404).json({ success: false, message: 'Order not found' });
  }
  return res.status(200).json({ success: true, data: order });
});
