import { getAllProductCatalogService, getProductCatalogByIdService, createProductCatalogService, 
    updateProductCatalogService, deleteProductCatalogService , getAllProductsService
  } from '../models/productCatalogModel.js';
import { handlerResponse } from '../utils/handlerResponse.js';

  export const getAllProductCatalog = async (req, res, next) => {
    try {
      const products = await getAllProductCatalogService();
      handlerResponse(res, 200, 'Product catalog fetched successfully', products);
    } catch (err) {
      next(err);
    }
  };
  
 export const getProductCatalogById = async (req, res, next) => {
    const { id } = req.params;
    try {
      const product = await getProductCatalogByIdService(id);
      if (!product) return handlerResponse(res, 404, 'Product not found');
      handlerResponse(res, 200, 'Product fetched successfully', product);
    } catch (err) {
      next(err);
    }
  };
  export const createProductCatalog = async (req, res, next) => {
    const { name, price } = req.body;
    if (!name || price == null || price <= 0) return handlerResponse(res, 400, 'Name and positive price required');
    try {
      const newProduct = await createProductCatalogService(name, price);
      handlerResponse(res, 201, 'Product created successfully', newProduct);
    } catch (err) {
      next(err);
    }
  };
  export const updateProductCatalog = async (req, res, next) => {
    const { id } = req.params;
    const { name, price } = req.body;
    if (!name || price == null || price <= 0) return handlerResponse(res, 400, 'Name and positive price required');
    try {
      const updatedProduct = await updateProductCatalogService(id, name, price);
      if (!updatedProduct) return handlerResponse(res, 404, 'Product not found');
      handlerResponse(res, 200, 'Product updated successfully', updatedProduct);
    } catch (err) {
      next(err);
    }
  };
  export const deleteProductCatalog = async (req, res, next) => {
    const { id } = req.params;
    try {
      const deletedProduct = await deleteProductCatalogService(id);
      if (!deletedProduct) return handlerResponse(res, 404, 'Product not found');
      handlerResponse(res, 200, 'Product deleted successfully', deletedProduct);
    } catch (err) {
      next(err);
    }
  };
// get all products 
  export const getProducts = async (req, res, next) => {
    try {
      const products = await getAllProductsService();
      handlerResponse(res, 200, 'Products fetched successfully', products);
    } catch (err) {
      next(err);
    }
  };