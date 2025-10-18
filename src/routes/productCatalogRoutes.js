import express from 'express';
import { getAllProductCatalog , createProductCatalog, getProductCatalogById, updateProductCatalog, deleteProductCatalog, getProducts} from '../controllers/productCatalogController.js';

const router = express.Router();

router.get('/productcatalog', getAllProductCatalog);
router.post('/productcatalog', createProductCatalog);
router.get('/productcatalog/:id', getProductCatalogById);
router.put('/productcatalog/:id', updateProductCatalog);
router.delete('/productcatalog/:id', deleteProductCatalog);

router.get('/products', getProducts);

export default router;