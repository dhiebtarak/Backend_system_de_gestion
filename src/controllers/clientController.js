import { createClientService, getAllClientsService, getClientByIdService, updateClientService, deleteClientService, 
    getOrdersByClientService, createOrderService, updateOrderService, deleteOrderService, 
    getPaymentsByClientService, createPaymentService, updatePaymentService, deletePaymentService,
    getPaymentByIdService, getOrderByIdService,
    getClientBalanceByIdService
} from '../models/clientModel.js';
import { handlerResponse } from '../utils/handlerResponse.js';

export const createClient =  async (req, res, next) => {
  const { phone, name } = req.body;
  try {
    const newClient = await createClientService(phone, name);
    handlerResponse(res, 201, 'Client created successfully', newClient);
  } catch (err) {
    next(err);
  }
}

export const getAllClients = async (req, res, next) => {
    try {
      const clients = await getAllClientsService();
      handlerResponse(res, 200, 'Client fetched successfully', clients);
    } catch (err) {
      next(err);
    }
  }

export const getClientById = async (req, res, next) => {
    const { id } = req.params;
    try {
      const client = await getClientByIdService(id);
      if (!client) {
        return handlerResponse(res, 404, 'Client not found');
      }
      handlerResponse(res, 200, 'Client fetched successfully', client);
    } catch (err) {
      next(err);
    }
  }

export const updateClient = async (req, res, next) => {
    const { id } = req.params;
    const { phone, name } = req.body;
    try {
      const updatedClient = await updateClientService(id, phone, name);
      if (!updatedClient) {
        return handlerResponse(res, 404, 'Client not found');
      }
      handlerResponse(res, 200, 'Client updated successfully', updatedClient);
    } catch (err) {
      next(err);
    }
  }
export const deleteClient = async (req, res, next) => {
    const { id } = req.params;
    try {
      const deletedClient = await deleteClientService(id);
      if (!deletedClient) {
        return handlerResponse(res, 404, 'Client not found');
      }
      handlerResponse(res, 200, 'Client deleted successfully', deletedClient);
    } catch (err) {
      next(err);
    }
  }
// order management endpoints
  export const getOrdersByClient = async (req, res, next) => {
    const { id } = req.params;
    try {
      const client = await getClientByIdService(id);
      if (!client) return handlerResponse(res, 404, 'Client not found');
      const orders = await getOrdersByClientService(id);
      handlerResponse(res, 200, 'Orders fetched successfully', orders);
    } catch (err) {
      next(err);
    }
  };
  
  export const createOrder = async (req, res, next) => {
    const { id } = req.params;
    const { product_name:productName, quantity : quantity, product_price : price , production_date: productionDate, status:  status } = req.body; // Changed productId to productName
    if (!productName || !productionDate || quantity < 0 || price < 0) {
      return handlerResponse(res, 400, 'Product name, production date, and non-negative quantity required');
    }
    try {
      const client = await getClientByIdService(id);
      if (!client) return handlerResponse(res, 404, 'Client not found');
      const newOrder = await createOrderService(id, productName, quantity, price, productionDate, status );
      handlerResponse(res, 201, 'Order created successfully', newOrder);
    } catch (err) {
      if (err.message === 'Product not found') {
        return handlerResponse(res, 404, 'Product not found');
      }
      next(err); // Pass other errors to global handler
    }
  };
  
  export const updateOrder = async (req, res, next) => {
    const { orderId } = req.params;
    const { quantity, production_date: productionDate, product_price: price, status, product_name: productName } = req.body;
    if (price !== null && price < 0) return handlerResponse(res, 400, 'Non-negative price required');
    if (productName && !productName.trim()) return handlerResponse(res, 400, 'Valid product name required');
    try {
      const existingOrder = await getOrderByIdService(orderId);
      if (!existingOrder) return handlerResponse(res, 404, 'Order not found');
      const updatedOrder = await updateOrderService(orderId, quantity, productionDate, status, price, productName);
      handlerResponse(res, 200, 'Order updated successfully', updatedOrder);
    } catch (err) {
      if (err.message === 'Order not found' || err.message === 'Failed to update product catalog') {
        return handlerResponse(res, 404, err.message);
      }
      next(err); // Pass other errors to global handler
    }
  };
  export const deleteOrder = async (req, res, next) => {
    const { orderId } = req.params;
    try {
      const deletedOrder = await deleteOrderService(orderId);
      if (!deletedOrder) return handlerResponse(res, 404, 'Order not found');
      handlerResponse(res, 200, 'Order deleted successfully', deletedOrder);
    } catch (err) {
      next(err);
    }
  };
  
  // Payment Management Endpoints
  export const getPaymentsByClient = async (req, res, next) => {
    const { id } = req.params;
    try {
      const client = await getClientByIdService(id);
      if (!client) return handlerResponse(res, 404, 'Client not found');
      const payments = await getPaymentsByClientService(id);
      handlerResponse(res, 200, 'Payments fetched successfully', payments);
    } catch (err) {
      next(err);
    }
  };
  
  export const createPayment = async (req, res, next) => {
    const { id } = req.params;
    const { payment_date: paymentDate, amount } = req.body;
    console.log(req.body);
    if (!paymentDate || amount == null || amount <= 0) {
      return handlerResponse(res, 400, 'Valid payment date and positive amount required');
    }
    try {
      const client = await getClientByIdService(id);
      if (!client) return handlerResponse(res, 404, 'Client not found');
      const newPayment = await createPaymentService(id, paymentDate, amount);
      handlerResponse(res, 201, 'Payment created successfully', newPayment);
    } catch (err) {
      next(err);
    }
  };
  
  export const updatePayment = async (req, res, next) => {
    const { paymentId } = req.params;
    const { payment_date: paymentDate, amount } = req.body;
    if (!paymentDate || amount == null || amount <= 0) {
      return handlerResponse(res, 400, 'Valid payment date and positive amount required');
    }
    try {
      const existingPayment = await getPaymentByIdService(paymentId);
      if (!existingPayment) return handlerResponse(res, 404, 'Payment not found');
      const updatedPayment = await updatePaymentService(paymentId, paymentDate, amount);
      handlerResponse(res, 200, 'Payment updated successfully', updatedPayment);
    } catch (err) {
      next(err);
    }
  };
  
  export const deletePayment = async (req, res, next) => {
    const { paymentId } = req.params;
    try {
      const deletedPayment = await deletePaymentService(paymentId);
      if (!deletedPayment) return handlerResponse(res, 404, 'Payment not found');
      handlerResponse(res, 200, 'Payment deleted successfully', deletedPayment);
    } catch (err) {
      next(err);
    }
  };

  export const getClientBalanceById = async (req, res, next) => {
    const { id } = req.params;
    try {
      const balance = await getClientBalanceByIdService(id);
      if (balance === null || balance === undefined) {
        return handlerResponse(res, 404, 'Client not found or balance unavailable');
      }
      handlerResponse(res, 200, 'Client balance fetched successfully', balance);
    } catch (err) {
      next(err);
    }
  };