import pool from "../config/db.js";

export const getAllClientsService = async () => {
        const result = await pool.query('SELECT * FROM clients');
        return result.rows;
};

export const getClientByIdService = async (id) => {
    const result = await pool.query('SELECT * FROM clients WHERE client_id = $1', [id]);
    return result.rows[0];
};

export const createClientService = async (phone , name) => {
    const result = await pool.query(
        'INSERT INTO clients (phone, name) VALUES ($1, $2) RETURNING *',
        [phone, name]
      );
      return result.rows[0];
};

export const updateClientService = async (id, phone, name) => {
    const result = await pool.query(
        'UPDATE clients SET phone = $1, name = $2 WHERE client_id = $3 RETURNING *',
        [phone, name, id]
      );
      return result.rows[0];
};

export const deleteClientService = async (id) => {
    const result = await pool.query(
        'DELETE FROM clients WHERE client_id = $1 RETURNING *',
        [id]
    );
    return result.rows[0] || null; // Return null if no row is deleted
};

// Order Management: Get all orders for a client (with product details)
export const getOrdersByClientService = async (clientId) => {
    const result = await pool.query(`
      SELECT p.*, pc.name as product_name, pc.price as product_price 
      FROM products p 
      JOIN productcatalog pc ON p.product_id = pc.product_id 
      WHERE p.client_id = $1 
      ORDER BY p.production_date DESC
    `, [clientId]);
    return result.rows;
  };
  
  //get order by id
    export const getOrderByIdService = async (orderId) => {
        const result = await pool.query(`
        SELECT p.*, pc.name as product_name, pc.price as product_price 
        FROM products p 
        JOIN productcatalog pc ON p.product_id = pc.product_id 
        WHERE p.id = $1
        `, [orderId]);
        return result.rows[0] || null;
    };

  export const createOrderService = async (clientId, productName, quantity = 1, price, productionDate, status = 'non livree') => {
      // First, get the productId from productName
      let productId = await getProductIdByNamePriceService(productName, price); // Use let instead of const
      let newProduct = null;
  
      if (!productId) {
        // If product does not exist in productcatalog, create it
        newProduct = await pool.query(
          'INSERT INTO productcatalog (name, price) VALUES ($1, $2) RETURNING product_id',
          [productName, price]
        );
        productId = newProduct.rows[0].product_id; // Assign the new product_id
      }
  
      // Now, create the order in Products table
      const result = await pool.query(
        `INSERT INTO products (client_id, product_id, quantity, production_date, status) 
         VALUES ($1, $2, $3, $4, $5) RETURNING *`,
        [clientId, productId, quantity, productionDate, status]
      );
      return result.rows[0];
  };

  // Service to get productId by productName
  export const getProductIdByNamePriceService = async (productName, price) => {
    const result = await pool.query(
      'SELECT product_id FROM productcatalog WHERE name = $1 AND price = $2',
      [productName, price]
    );
    return result.rows[0]?.product_id || null; // Return null if not found
  };

  export const updateProductCatalogPriceService = async (productId, price) => {
    const result = await pool.query(
      `UPDATE productcatalog SET price = $1 WHERE product_id = $2 RETURNING *`,
      [price, productId]
    );
    return result.rows[0] || null;
  };
  // update order
  export const updateOrderService = async (orderId, quantity, productionDate, status = "non livree", price , productName = null) => {
    const order = await getOrderByIdService(orderId); // Fetch the existing order
    if (!order) {
      throw new Error('Order not found'); // Early validation
    }
  
    // Start a transaction to ensure consistency between Products and ProductCatalog updates
    const dbClient = await pool.connect();
    try {
      await dbClient.query('BEGIN');
  
      // Update the Products table
      const productUpdateResult = await dbClient.query(
        `UPDATE products SET quantity = $1, production_date = $2, status = $3 
         WHERE id = $4 RETURNING *`,
        [quantity, productionDate, status, orderId]
      );
  
      // Update ProductCatalog if price or productName is provided
      let catalogUpdateResult = null;
      if ((price !== null && price >= 0) || productName) {
        const updates = [];
        const values = [order.product_id];
        let paramIndex = 2;
  
        if (price !== null && price >= 0) {
          updates.push(`price = $${paramIndex}`);
          values.push(price);
          paramIndex++;
        }
        if (productName) {
          updates.push(`name = $${paramIndex}`);
          values.push(productName);
          paramIndex++;
        }
  
        const updateQuery = `UPDATE productcatalog SET ${updates.join(', ')} WHERE product_id = $1 RETURNING *`;
        catalogUpdateResult = await dbClient.query(updateQuery, values);
        if (!catalogUpdateResult.rows[0]) {
          throw new Error('Failed to update product catalog');
        }
      }
  
      await dbClient.query('COMMIT');
      return productUpdateResult.rows[0]; // Return the updated order
    } catch (err) {
      await dbClient.query('ROLLBACK');
      throw err;
    } finally {
      dbClient.release();
    }
  };
  
  // Delete order
  export const deleteOrderService = async (orderId) => {
    const result = await pool.query(
      'DELETE FROM products WHERE id = $1 RETURNING *',
      [orderId]
    );
    return result.rows[0] || null;
  };
  
  // Payment Management: Get all payments for a client
  export const getPaymentsByClientService = async (clientId) => {
    const result = await pool.query(`
      SELECT * FROM payments 
      WHERE client_id = $1 
      ORDER BY payment_date DESC
    `, [clientId]);
    return result.rows;
  };
  
  // Create a payment for a client
  export const createPaymentService = async (clientId, paymentDate, amount) => {
    const result = await pool.query(
      'INSERT INTO payments (client_id, payment_date, amount) VALUES ($1, $2, $3) RETURNING *',
      [clientId, paymentDate, amount]
    );
    return result.rows[0];
  };
  // get payment by id
  export const getPaymentByIdService = async (paymentId) => {
    const result = await pool.query('SELECT * FROM payments WHERE id = $1', [paymentId]);
    return result.rows[0] || null;
  };

  // Update payment
  export const updatePaymentService = async (paymentId, paymentDate, amount) => {
    const result = await pool.query(
      'UPDATE payments SET payment_date = $1, amount = $2 WHERE id = $3 RETURNING *',
      [paymentDate, amount, paymentId]
    );
    return result.rows[0] || null;
  };
  
  // Delete payment
  export const deletePaymentService = async (paymentId) => {
    const result = await pool.query(
      'DELETE FROM payments WHERE id = $1 RETURNING *',
      [paymentId]
    );
    return result.rows[0] || null;
  };

  // Get client balance by id
  export const getClientBalanceByIdService = async (clientId) => {
    const paymentsResult = await pool.query(
      'SELECT public.get_client_balance($1);',
      [clientId]
    );
    return paymentsResult.rows[0] || null;
  };
