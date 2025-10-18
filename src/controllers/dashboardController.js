import { getDashboardTotalRevenurService, getClientsBalanceOwedService } from "../models/dashboardModel.js";
import { handlerResponse } from "../utils/handlerResponse.js";

export const getDashboardtotalRevenue = async (req, res, next) => {
    try {
        const totalRevenue = await getDashboardTotalRevenurService();
        handlerResponse(res, 200, 'Total revenue fetched successfully',  totalRevenue );
    } catch (err) {
        next(err);
    }
}

export const getClientsBalanceOwed = async (req, res, next) => {
    try {
        const balanceOwed = await getClientsBalanceOwedService();
        handlerResponse(res, 200, 'Clients balance owed fetched successfully',  balanceOwed );
    } catch (err) {
        next(err);
    }
}