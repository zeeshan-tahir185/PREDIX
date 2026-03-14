export function success(res, data, message = null) {
  return res.status(200).json({
    success: true,
    data: data ?? null,
    ...(message && { message }),
  });
}

export function error(res, message, statusCode = 400, err = null) {
  return res.status(statusCode).json({
    success: false,
    message: message || 'Request failed',
    ...(err && typeof err === 'object' && { error: err }),
  });
}
