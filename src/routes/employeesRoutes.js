import express from 'express'; 
import { 
    getAllEmployees, getEmployeeById, createEmployee, updateEmployee, deleteEmployee,
    getWorkHoursByEmployee, createWorkHour, updateWorkHour, deleteWorkHour, getWorkDaysForMonth,
    getTotalWorkedHours
  } from '../controllers/employeesController.js';
import { validateEmployee } from '../middleware/inputValidator.js';
  
const router = express.Router();
  
// Employee CRUD
router.get('/employees', getAllEmployees);
router.get('/employees/:id', getEmployeeById);
router.post('/employees', createEmployee);
router.put('/employees/:id',  updateEmployee);
router.delete('/employees/:id', deleteEmployee);
  
// Work Hours Management
router.get('/employees/:id/work-hours', getWorkHoursByEmployee);
router.post('/employees/:id/work-hours', createWorkHour);
router.put('/employees/work-hours/:workId', updateWorkHour);
router.delete('/employees/work-hours/:workId', deleteWorkHour);

// Summary: Total worked hours for month/year (query params)
router.get('/employees/:id/work-hours/summary', getTotalWorkedHours);

// Expected hours for month/year
router.get('/employees/expected-hours/:year/:month', getWorkDaysForMonth);
  
export default router;