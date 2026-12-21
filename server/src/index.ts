import 'dotenv/config'; // must be first so env vars exist before other modules read them
import { connectDB } from './config/db';
import app from './app';

// Fail fast instead of running with a missing/weak signing secret.
if (!process.env.JWT_SECRET) {
  console.error('JWT_SECRET is not set. See server/.env.example');
  process.exit(1);
}

// Connect to database
connectDB();

const port = process.env.PORT || 5001;

app.listen(port, () => {
  console.log(`Server is running on port ${port}`);
});
