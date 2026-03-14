import express from 'express';
import cors from 'cors';
import { config } from './config.js';
import authRoutes from './routes/auth.js';
import referralRoutes from './routes/referrals.js';
import walletRoutes from './routes/wallet.js';
import tradesRoutes from './routes/trades.js';
import userRoutes from './routes/users.js';
import feedRoutes from './routes/feed.js';

const app = express();

app.use(cors());
app.use(express.json());

app.use((req, res, next) => {
  const start = Date.now();
  res.on('finish', () => {
    const ms = Date.now() - start;
    console.log(`[${new Date().toISOString()}] ${req.method} ${req.originalUrl} ${res.statusCode} ${ms}ms`);
  });
  next();
});

app.use('/api/v1/auth', authRoutes);
app.use('/api/v1/referrals', referralRoutes);
app.use('/api/v1/wallet', walletRoutes);
app.use('/api/v1/trades', tradesRoutes);
app.use('/api/v1/users', userRoutes);
app.use('/api/v1/feed', feedRoutes);

app.get('/api/v1/health', (req, res) => {
  res.json({ ok: true });
});

const port = config.port;
app.listen(port, () => {
  console.log(`Predix API listening on port ${port}`);
});
