class DatabaseTables {
  DatabaseTables._();

  static const String favorites = 'favorites';
  static const String productOverrides = 'product_overrides';
  static const String userOverrides = 'user_overrides';
  static const String todoOverrides = 'todo_overrides';
  static const String cartDrafts = 'cart_drafts';
  static const String cartItems = 'cart_items';
  static const String invoices = 'invoices';
  static const String invoiceItems = 'invoice_items';

  static const List<String> createStatements = [

    // Favorites

    '''
    CREATE TABLE $favorites (
      account_id INTEGER NOT NULL CHECK(account_id > 0),
      product_key TEXT NOT NULL,
      created_at TEXT NOT NULL,
      PRIMARY KEY(account_id, product_key)
    )
    ''',

    // Product overrides

    '''
    CREATE TABLE $productOverrides (
      account_id INTEGER NOT NULL CHECK(account_id > 0),
      record_key TEXT NOT NULL,
      remote_id INTEGER CHECK(remote_id > 0),
      payload_json TEXT NOT NULL DEFAULT '{}',
      is_deleted INTEGER NOT NULL DEFAULT 0
        CHECK(is_deleted IN (0, 1)),
      updated_at TEXT NOT NULL,
      PRIMARY KEY(account_id, record_key),
      UNIQUE(account_id, remote_id)
    )
    ''',

    // User overrides

    '''
    CREATE TABLE $userOverrides (
      account_id INTEGER NOT NULL CHECK(account_id > 0),
      record_key TEXT NOT NULL,
      remote_id INTEGER CHECK(remote_id > 0),
      payload_json TEXT NOT NULL DEFAULT '{}',
      is_deleted INTEGER NOT NULL DEFAULT 0
        CHECK(is_deleted IN (0, 1)),
      updated_at TEXT NOT NULL,
      PRIMARY KEY(account_id, record_key),
      UNIQUE(account_id, remote_id)
    )
    ''',

    // Todo overrides

    '''
    CREATE TABLE $todoOverrides (
      account_id INTEGER NOT NULL CHECK(account_id > 0),
      record_key TEXT NOT NULL,
      remote_id INTEGER CHECK(remote_id > 0),
      user_key TEXT NOT NULL,
      payload_json TEXT NOT NULL DEFAULT '{}',
      is_deleted INTEGER NOT NULL DEFAULT 0
        CHECK(is_deleted IN (0, 1)),
      updated_at TEXT NOT NULL,
      PRIMARY KEY(account_id, record_key),
      UNIQUE(account_id, remote_id)
    )
    ''',

    // Cart drafts

    '''
    CREATE TABLE $cartDrafts (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      account_id INTEGER NOT NULL CHECK(account_id > 0),
      customer_key TEXT NOT NULL,
      customer_name TEXT NOT NULL,
      currency_code TEXT NOT NULL
        CHECK(length(currency_code) = 3),
      discount_type TEXT NOT NULL DEFAULT 'none',
      discount_value INTEGER NOT NULL DEFAULT 0,
      status TEXT NOT NULL DEFAULT 'draft'
        CHECK(status IN ('draft', 'invoiced')),
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,

      UNIQUE(id, account_id),

      CHECK(
        (discount_type = 'none' AND discount_value = 0)
        OR
        (discount_type = 'fixed' AND discount_value >= 0)
        OR
        (
          discount_type = 'percentage'
          AND discount_value BETWEEN 0 AND 10000
        )
      )
    )
    ''',

    // Cart items

    '''
    CREATE TABLE $cartItems (
      cart_id INTEGER NOT NULL,
      product_key TEXT NOT NULL,
      product_name TEXT NOT NULL,
      unit_price_minor INTEGER NOT NULL
        CHECK(unit_price_minor >= 0),
      quantity INTEGER NOT NULL CHECK(quantity > 0),

      PRIMARY KEY(cart_id, product_key),

      FOREIGN KEY(cart_id)
        REFERENCES $cartDrafts(id)
        ON DELETE CASCADE
    )
    ''',

    // Invoices

    '''
    CREATE TABLE $invoices (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      account_id INTEGER NOT NULL CHECK(account_id > 0),
      source_cart_id INTEGER NOT NULL UNIQUE,
      invoice_number TEXT NOT NULL UNIQUE,
      customer_key TEXT NOT NULL,
      customer_name TEXT NOT NULL,
      customer_snapshot_json TEXT NOT NULL DEFAULT '{}',

      currency_code TEXT NOT NULL
        CHECK(length(currency_code) = 3),

      subtotal_minor INTEGER NOT NULL
        CHECK(subtotal_minor >= 0),

      discount_minor INTEGER NOT NULL
        CHECK(
          discount_minor >= 0
          AND discount_minor <= subtotal_minor
        ),

      total_minor INTEGER NOT NULL
        CHECK(total_minor = subtotal_minor - discount_minor),

      status TEXT NOT NULL DEFAULT 'draft'
        CHECK(status IN ('draft', 'approved', 'cancelled')),

      created_at TEXT NOT NULL,

      FOREIGN KEY(source_cart_id, account_id)
        REFERENCES $cartDrafts(id, account_id)
        ON DELETE RESTRICT
    )
    ''',

    // Invoice items

    '''
    CREATE TABLE $invoiceItems (
      invoice_id INTEGER NOT NULL,
      product_key TEXT NOT NULL,
      product_name TEXT NOT NULL,

      unit_price_minor INTEGER NOT NULL
        CHECK(unit_price_minor >= 0),

      quantity INTEGER NOT NULL CHECK(quantity > 0),

      line_total_minor INTEGER NOT NULL
        CHECK(line_total_minor = unit_price_minor * quantity),

      PRIMARY KEY(invoice_id, product_key),

      FOREIGN KEY(invoice_id)
        REFERENCES $invoices(id)
        ON DELETE CASCADE
    )
    ''',

    // Indexes

    '''
    CREATE INDEX idx_todo_overrides_user
    ON $todoOverrides(account_id, user_key)
    ''',

    '''
    CREATE INDEX idx_cart_drafts_account_status
    ON $cartDrafts(account_id, status)
    ''',

    '''
    CREATE INDEX idx_invoices_account_date
    ON $invoices(account_id, created_at)
    ''',

    '''
    CREATE INDEX idx_invoices_account_customer
    ON $invoices(account_id, customer_name)
    ''',
  ];
}