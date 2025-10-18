import express from 'express';
import { getDashboardtotalRevenue , getClientsBalanceOwed} from '../controllers/dashboardController.js';

const router = express.Router();
// Get dashboard statistics
router.get('/dashboard/total_revenue', getDashboardtotalRevenue);
// get clients balance owed
router.get('/dashboard/clients_balance_owed', getClientsBalanceOwed);

export default router;
