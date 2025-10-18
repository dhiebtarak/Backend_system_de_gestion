// standerdized response structure
const handlerResponse = (res, statusCode, message, data = null) => {
    res.status(statusCode).json({
      status: statusCode,
      message,
      data,
    });
}
export { handlerResponse };
