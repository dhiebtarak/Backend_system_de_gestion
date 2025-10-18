import Joi from "joi";

// Existing Client Schema and Validation
const clientSchema = Joi.object({
  phone: Joi.string().pattern(/^[0-9]{8}$/).required(),
  name: Joi.string().min(3).max(30).required()
});

export const validateClient = (req, res, next) => {
  const { error } = clientSchema.validate(req.body);
  if (error) {
    return res.status(400).json({
      status: 400,
      message: error.details[0].message
    });
  }
  next();
};

// Existing Employee Schema and Validation
const employeeSchema = Joi.object({
  phone: Joi.string().pattern(/^[0-9]{8}$/).required(),
  name: Joi.string().min(3).max(30).required(),
  hour_price: Joi.number().positive().required()
});

export const validateEmployee = (req, res, next) => {
  const { error } = employeeSchema.validate(req.body);
  if (error) {
    return res.status(400).json({
      status: 400,
      message: error.details[0].message
    });
  }
  next();
};

// ProductCatalog Schema and Validation
const productCatalogSchema = Joi.object({
  name: Joi.string().min(1).max(100).required(),
  price: Joi.number().positive().precision(2).max(999999.99).required() // Matches DECIMAL(10,2)
});

export const validateProductCatalog = (req, res, next) => {
  const { error } = productCatalogSchema.validate(req.body);
  if (error) {
    return res.status(400).json({
      status: 400,
      message: error.details[0].message
    });
  }
  next();
};

// Payments Schema and Validation
const paymentSchema = Joi.object({
  payment_date: Joi.date().required(),
  amount: Joi.number().positive().precision(2).max(999999.99).required() // Matches DECIMAL(10,2)
});

export const validatePayment = (req, res, next) => {
  const { error } = paymentSchema.validate(req.body);
  if (error) {
    return res.status(400).json({
      status: 400,
      message: error.details[0].message
    });
  }
  next();
};

// Products Schema and Validation
const productSchema = Joi.object({
  quantity: Joi.number().integer().min(1).default(1),
  production_date: Joi.date().iso().required(),
  status: Joi.string().valid('non livree', 'livree').default('non livree'),
  product_name: Joi.string().min(1).max(100).allow(null).optional() ,// Added for ProductCatalog update
  product_price : Joi.number().min(0).precision(2).max(999999.99).allow(null).optional() // Added for ProductCatalog update
});

export const validateProduct = (req, res, next) => {
  const { error } = productSchema.validate(req.body);
  if (error) {
    return res.status(400).json({
      status: 400,
      message: error.details[0].message
    });
  }
  next();
};