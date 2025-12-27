# Admin Role Feature - Setup Instructions

## Creating an Admin User

To create an admin user, run the following in the Rails console:

```ruby
# Open Rails console
rails console

# For existing user - make them admin:
user = User.find_by(email: 'your-email@example.com')
user.update(role: 'admin')

# OR create a new admin user:
User.create!(
  email: 'admin@example.com',
  password: 'your-secure-password',
  role: 'admin',
  confirmed_at: Time.current  # Skip email confirmation
)
```

## Accessing the Admin Panel

Once you have an admin user:

1. Sign in at `/users/sign_in`
2. Navigate to `/admin` or `/admin/stocks`
3. You'll see all stocks with their last sync times
4. Click "Edit" on any stock to update its custom name

## Features

### Admin Panel (`/admin/stocks`)
- Lists all stocks in the database
- Shows: Symbol, Name, Custom Name, Index, Last Synced
- Edit button for each stock

### Edit Stock (`/admin/stocks/:id/edit`)
- Update the custom name for any stock
- View when the stock was last synced
- See stock details (symbol, name, index)

### Last Sync Tracking
- The `last_synced_at` timestamp updates automatically when `rails data:daily_update` runs
- Only updates on successful sync
- Shows "Never" if stock hasn't been synced yet

## Authorization

- Only users with `role: 'admin'` can access the admin panel
- Regular users are redirected to the homepage with an alert message
- Unauthenticated users are redirected to sign in

