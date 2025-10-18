import express from 'express';
import { getAllClients , getClientById , createClient , updateClient , 
    deleteClient,getOrdersByClient, createOrder, updateOrder, deleteOrder
, getPaymentsByClient, createPayment, updatePayment, deletePayment,
getClientBalanceById
 } from '../controllers/clientController.js';
import { validateClient , validatePayment, validateProduct} from '../middleware/inputValidator.js';


const router = express.Router();

// Get all clients
router.get('/clients', getAllClients);
router.get('/clients/:id', getClientById);
router.post('/clients', validateClient, createClient);
router.put('/clients/:id',validateClient, updateClient);
router.delete('/clients/:id', deleteClient);
// Order Management
router.get('/clients/:id/orders', getOrdersByClient);
router.post('/clients/:id/orders', validateProduct, createOrder); // Validate before create
router.put('/clients/orders/:orderId', validateProduct, updateOrder); // Validate before update
router.delete('/clients/orders/:orderId', deleteOrder);

// Payment Management
router.get('/clients/:id/payments', getPaymentsByClient);
router.post('/clients/:id/payments', validatePayment, createPayment); // Validate before create
router.put('/clients/payments/:paymentId', validatePayment, updatePayment); // Validate before update
router.delete('/clients/payments/:paymentId', deletePayment);

// client balance
router.get('/clients/:id/balance', getClientBalanceById);


export default router;