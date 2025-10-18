import express from 'express';
import pool from './config/db.js';
import cors from 'cors';
import dotenv from 'dotenv';
import clientRoutes from './routes/clientRoutes.js';
import employeesRoutes from './routes/employeesRoutes.js';
import productCatalogRoutes from './routes/productCatalogRoutes.js';
import dashboardRoutes from './routes/dashboardRoutes.js';
import errorHandling from './middleware/errorHandler.js';
dotenv.config();

const app = express();
const port = process.env.PORT || 3001;


//app.use(cors({ origin: 'http://localhost:4200' })); // Allow Angular
app.use(express.json());
app.use(cors()); // Allow all origins

// ROUTES
// Clients

app.use('/api/V1', clientRoutes);
app.use('/api/V1', employeesRoutes);
app.use('/api/v1', productCatalogRoutes);
app.use('/api/V1', dashboardRoutes);

// testing 
app.get('/', async(req, res) => {
  console.log('test');
  const result = await pool.query('SELECT NOW()');
  res.send(result.rows[0]);
});

// ERROR HANDLING MIDDLEWARE
app.use(errorHandling); 

app.listen(port, () => {
  console.log(`Server is running on http://localhost:${port}`);
});