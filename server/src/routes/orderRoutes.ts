import express from 'express';
import {
  createOrder,
  getMyOrders,
  getOrder,
  cancelOrder,
  getAllOrders,
  updateOrderStatus,
} from '../controllers/orderController';
import { protect, restrictTo } from '../middleware/authMiddleware';

const router = express.Router();

router.use(protect);

// Customer
router.post('/', createOrder);
router.get('/', getMyOrders);

// Admin (declared before '/:id' so 'admin' is not treated as an id)
router.get('/admin/all', restrictTo('admin'), getAllOrders);
router.patch('/:id/status', restrictTo('admin'), updateOrderStatus);

router.get('/:id', getOrder);
router.patch('/:id/cancel', cancelOrder);

export default router;
