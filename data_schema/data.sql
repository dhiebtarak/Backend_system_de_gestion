-- Create Clients table
CREATE TABLE IF NOT EXISTS Clients (
  client_id SERIAL PRIMARY KEY,
  phone VARCHAR(20) UNIQUE NOT NULL,
  name VARCHAR(100) NOT NULL
);

-- Create ProductCatalog table
CREATE TABLE IF NOT EXISTS ProductCatalog (
  product_id SERIAL PRIMARY KEY,
  name VARCHAR(100) NOT NULL,
  price DECIMAL(10,2) NOT NULL
);

-- Create Employees table
CREATE TABLE IF NOT EXISTS Employees (
  employee_id SERIAL PRIMARY KEY,
  phone VARCHAR(20) UNIQUE NOT NULL,
  name VARCHAR(100) NOT NULL,
  hour_price DECIMAL(10,2) NOT NULL
);

-- Create Payments table
CREATE TABLE IF NOT EXISTS Payments (
  id SERIAL PRIMARY KEY,
  client_id INTEGER NOT NULL,
  payment_date DATE NOT NULL,
  amount DECIMAL(10,2) NOT NULL,
  FOREIGN KEY (client_id) REFERENCES Clients(client_id),
  UNIQUE (client_id, payment_date)
);

-- Create Products table
CREATE TABLE IF NOT EXISTS Products (
  id SERIAL PRIMARY KEY,
  client_id INTEGER,
  product_id INTEGER,
  quantity INT DEFAULT 1,
  production_date DATE NOT NULL,
  status VARCHAR(20) DEFAULT 'non livree',
  FOREIGN KEY (client_id) REFERENCES Clients(client_id),
  FOREIGN KEY (product_id) REFERENCES ProductCatalog(product_id)
);

-- Create WorkHistory table
CREATE TABLE IF NOT EXISTS WorkHistory (
  id SERIAL PRIMARY KEY,
  employee_id INTEGER,
  work_date DATE NOT NULL,
  worked_hours DECIMAL(6,2) NOT NULL,
  FOREIGN KEY (employee_id) REFERENCES Employees(employee_id),
  UNIQUE (employee_id, work_date)
);


