class ApiEndpoints {
  ApiEndpoints._();

  static const String baseUrl = 'https://dummyjson.com';

  // Authentication
  static const String login = '/auth/login';
  static const String me = '/auth/me';
  static const String refreshToken = '/auth/refresh';

  // Products
  static const String products = '/products';
  static const String searchProducts = '/products/search';
  static const String addProduct = '/products/add';

  static const String categories = '/products/categories';
  static const String categoryList = '/products/category-list';

  static String productById(int id) => '/products/$id';

  static String productsByCategory(String slug) =>
      '/products/category/${Uri.encodeComponent(slug)}';

  // Users
  static const String users = '/users';
  static const String searchUsers = '/users/search';
  static const String filterUsers = '/users/filter';
  static const String addUser = '/users/add';

  static String userById(int id) => '/users/$id';

  // Carts
  static const String carts = '/carts';
  static const String addCart = '/carts/add';

  static String cartById(int id) => '/carts/$id';

  static String cartsByUser(int userId) =>
      '/carts/user/$userId';

  // Todos
  static const String todos = '/todos';
  static const String addTodo = '/todos/add';

  static String todoById(int id) => '/todos/$id';

  static String todosByUser(int userId) =>
      '/todos/user/$userId';
}