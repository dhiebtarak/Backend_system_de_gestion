import { 
  getAllEmployeesService, getEmployeeByIdService, createEmployeeService, updateEmployeeService, deleteEmployeeService,
  getWorkHoursByEmployeeService, createWorkHourService, updateWorkHourService, deleteWorkHourService, 
  getTotalWorkedHoursService, getWorkDaysForMonthService, 
} from '../models/employeesModel.js';
import { handlerResponse } from '../utils/handlerResponse.js';

export const getAllEmployees = async (req, res, next) => {
  try {
    const employees = await getAllEmployeesService();
    handlerResponse(res, 200, 'Employees fetched successfully', employees);
  } catch (err) {
    next(err);
  }
};

export const getEmployeeById = async (req, res, next) => {
  const { id } = req.params;
  try {
    const employee = await getEmployeeByIdService(id);
    if (!employee) return handlerResponse(res, 404, 'Employee not found');
    handlerResponse(res, 200, 'Employee fetched successfully', employee);
  } catch (err) {
    next(err);
  }
};

export const createEmployee = async (req, res, next) => {
  const { phone, name, employee_type, hour_price, monthly_salary } = req.body;
  if (!phone || !name || !employee_type || (employee_type === 'hourly' && (hour_price == null || hour_price <= 0)) || (employee_type === 'monthly' && (monthly_salary == null || monthly_salary <= 0))) {
    return handlerResponse(res, 400, 'Invalid input: phone, name, employee_type required. For hourly: positive hour_price. For monthly: positive monthly_salary.');
  }
  try {
    const newEmployee = await createEmployeeService(phone, name, employee_type, hour_price, monthly_salary);
    handlerResponse(res, 201, 'Employee created successfully', newEmployee);
  } catch (err) {
    next(err);
  }
};

export const updateEmployee = async (req, res, next) => {
  const { id } = req.params;
  const { phone, name, employee_type, hour_price, monthly_salary } = req.body;
  if (!phone || !name || !employee_type || (employee_type === 'hourly' && (hour_price == null || hour_price <= 0)) || (employee_type === 'monthly' && (monthly_salary == null || monthly_salary <= 0))) {
    return handlerResponse(res, 400, 'Invalid input: phone, name, employee_type required. For hourly: positive hour_price. For monthly: positive monthly_salary.');
  }
  try {
    const updatedEmployee = await updateEmployeeService(id, phone, name, employee_type, hour_price, monthly_salary);
    if (!updatedEmployee) return handlerResponse(res, 404, 'Employee not found');
    handlerResponse(res, 200, 'Employee updated successfully', updatedEmployee);
  } catch (err) {
    next(err);
  }
};

export const deleteEmployee = async (req, res, next) => {
  const { id } = req.params;
  try {
    const deletedEmployee = await deleteEmployeeService(id);
    if (!deletedEmployee) return handlerResponse(res, 404, 'Employee not found');
    handlerResponse(res, 200, 'Employee deleted successfully', deletedEmployee);
  } catch (err) {
    next(err);
  }
};

// Work Hours Management Endpoints
export const getWorkHoursByEmployee = async (req, res, next) => {
  const { id } = req.params;
  try {
    const hours = await getWorkHoursByEmployeeService(id);
    handlerResponse(res, 200, 'Work hours fetched successfully', { hours});
  } catch (err) {
    next(err);
  }
};

export const createWorkHour = async (req, res, next) => {
  const { id } = req.params;
  const { work_date, worked_hours } = req.body;
  console.log(req.body);
  if (!work_date || worked_hours < 0) return handlerResponse(res, 400, 'Valid work date and positive hours required');
  try {
    const newWorkHour = await createWorkHourService(id, work_date, worked_hours);
    handlerResponse(res, 201, 'Work hours logged successfully', newWorkHour);
  } catch (err) {
    next(err);
  }
};

export const updateWorkHour = async (req, res, next) => {
  const { workId } = req.params;
  const { workedHours } = req.body;
  if (workedHours == null || workedHours <= 0) return handlerResponse(res, 400, 'Positive hours required');
  try {
    const updatedWorkHour = await updateWorkHourService(workId, workedHours);
    if (!updatedWorkHour) return handlerResponse(res, 404, 'Work hour entry not found');
    handlerResponse(res, 200, 'Work hours updated successfully', updatedWorkHour);
  } catch (err) {
    next(err);
  }
};

export const deleteWorkHour = async (req, res, next) => {
  const { workId } = req.params;
  try {
    const deletedWorkHour = await deleteWorkHourService(workId);
    if (!deletedWorkHour) return handlerResponse(res, 404, 'Work hour entry not found');
    handlerResponse(res, 200, 'Work hours deleted successfully', deletedWorkHour);
  } catch (err) {
    next(err);
  }
};

export const getTotalWorkedHours = async (req, res, next) => {
const { id } = req.params;
const { year, month } = req.query;
if (!year || !month) {
  return handlerResponse(res, 400, 'Missing required parameters: year and month');
}
try {
  const totalHours = await getTotalWorkedHoursService(id, year, month);
  handlerResponse(res, 200, 'Total worked hours fetched successfully', totalHours);
} catch (err) {
  next(err);
}
};

export const getWorkDaysForMonth = async (req, res, next) => {
  const { year, month } = req.params;
  if (!year || !month) {
    return handlerResponse(res, 400, 'Missing required parameters: year and month');
  }
  try {
    const expectedHours = await getWorkDaysForMonthService(year, month);
    handlerResponse(res, 200, 'Expected hours fetched successfully', { expectedHours });
  } catch (err) {
    next(err);
  }
};
