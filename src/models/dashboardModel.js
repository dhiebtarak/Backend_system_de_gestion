import pool from '../config/db.js';

export const getDashboardTotalRevenurService = async () => {
    const result = await pool.query(`
    SELECT COALESCE(SUM(total_orders), 0) AS total_revenue
    FROM public.client_balance;
    `);
    return result.rows[0].total_revenue || null;
}
// get clients balance_owed
export const getClientsBalanceOwedService = async () => {
    const result = await pool.query(`
    SELECT COALESCE(SUM(balance_owed), 0) AS total_balance_owed
    FROM public.client_balance;
    `);
    return result.rows[0].total_balance_owed || [];
}