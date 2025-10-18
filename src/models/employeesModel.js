import pool from "../config/db.js";

export const getAllEmployeesService = async () => {
  const result = await pool.query('SELECT * FROM employees ORDER BY name');
  return result.rows;
};

export const getEmployeeByIdService = async (id) => {
  const result = await pool.query('SELECT * FROM employees WHERE employee_id = $1', [id]);
  return result.rows[0] || null;
};

export const createEmployeeService = async (phone, name, employeeType, hourPrice, monthlySalary) => {
  const result = await pool.query(
    'INSERT INTO employees (phone, name, employee_type, hour_price, monthly_salary) VALUES ($1, $2, $3, $4, $5) RETURNING *',
    [phone, name, employeeType, hourPrice, monthlySalary]
  );
  return result.rows[0];
};

export const updateEmployeeService = async (id, phone, name, employeeType, hourPrice, monthlySalary) => {
  const result = await pool.query(
    'UPDATE employees SET phone = $1, name = $2, employee_type = $3, hour_price = $4, monthly_salary = $5 WHERE employee_id = $6 RETURNING *',
    [phone, name, employeeType, hourPrice, monthlySalary, id]
  );
  return result.rows[0] || null;
};

export const deleteEmployeeService = async (id) => {
  const result = await pool.query(
    'DELETE FROM employees WHERE employee_id = $1 RETURNING *',
    [id]
  );
  return result.rows[0] || null;
};

// Work Hours Management: Get all work hours for an employee (with total)
export const getWorkHoursByEmployeeService = async (employeeId) => {
  const result = await pool.query(`
    SELECT * FROM workhistory 
    WHERE employee_id = $1 
    ORDER BY work_date DESC
  `, [employeeId]);
  // Optional: Calculate total hours/pay (add to response in controller if needed)
  // const totalHours = result.rows.reduce((sum, row) => sum + parseFloat(row.worked_hours), 0);
  return result.rows;
};

// Log daily work hours for an employee
export const createWorkHourService = async (employeeId, workDate, workedHours) => {
  const result = await pool.query(
    'INSERT INTO workhistory (employee_id, work_date, worked_hours) VALUES ($1, $2, $3) RETURNING *',
    [employeeId, workDate, workedHours]
  );
  return result.rows[0];
};

// Update work hours entry
export const updateWorkHourService = async (workId, workedHours) => {
  const result = await pool.query(
    'UPDATE workhistory SET worked_hours = $1 WHERE id = $2 RETURNING *',
    [workedHours, workId]
  );
  return result.rows[0] || null;
};

// Delete work hours entry
export const deleteWorkHourService = async (workId) => {
  const result = await pool.query(
    'DELETE FROM workhistory WHERE id = $1 RETURNING *',
    [workId]
  );
  return result.rows[0] || null;
};

// Get total worked hours for a specific employee, month, and year
export const getTotalWorkedHoursService = async (employeeId, year, month) => {
  const result = await pool.query(`
    SELECT COALESCE(SUM(worked_hours), 0) AS total_hours
    FROM workhistory
    WHERE employee_id = $1
      AND EXTRACT(YEAR FROM work_date) = $2
      AND EXTRACT(MONTH FROM work_date) = $3
  `, [employeeId, year, month]);
  return parseFloat(result.rows[0].total_hours);
};

// Get expected hours for a given month and year (using the DB function)
export const getWorkDaysForMonthService = async (year, month) => {
  const parsedYear = parseInt(year, 10);
  const parsedMonth = parseInt(month, 10);

  if (isNaN(parsedYear) || isNaN(parsedMonth) || parsedMonth < 1 || parsedMonth > 12) {
    throw new Error('Invalid year or month. Year must be a number, month 1-12.');
  }

  try {
    const query = 'SELECT count_expected_hours($1, $2) AS expected_hours';
    const result = await pool.query(query, [parsedYear, parsedMonth]);
    return parseInt(result.rows[0].expected_hours, 10);
  } catch (error) {
    console.error('Error querying expected hours:', error);
    throw new Error('Internal server error while calculating expected hours');
  }
};