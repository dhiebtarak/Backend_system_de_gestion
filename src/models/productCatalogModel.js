import pool from "../config/db.js";

export const getAllProductCatalogService = async () => {
  const result = await pool.query('SELECT * FROM productcatalog ORDER BY name');
  return result.rows;
};

export const getProductCatalogByIdService = async (id) => {
  const result = await pool.query('SELECT * FROM productcatalog WHERE product_id = $1', [id]);
  return result.rows[0] || null;
};

export const createProductCatalogService = async (name, price) => {
  const result = await pool.query(
    'INSERT INTO productcatalog (name, price) VALUES ($1, $2) RETURNING *',
    [name, price]
  );
  return result.rows[0];
};

export const updateProductCatalogService = async (id, name, price) => {
  const result = await pool.query(
    'UPDATE productcatalog SET name = $1, price = $2 WHERE product_id = $3 RETURNING *',
    [name, price, id]
  );
  return result.rows[0] || null;
};

export const deleteProductCatalogService = async (id) => {
  const result = await pool.query(
    'DELETE FROM productcatalog WHERE product_id = $1 RETURNING *',
    [id]
  );
  return result.rows[0] || null;
};

// get all products 
export const getAllProductsService = async () => {
  const result = await pool.query(
    'SELECT * FROM products ORDER BY production_date'
  );
  return result.rows;
};