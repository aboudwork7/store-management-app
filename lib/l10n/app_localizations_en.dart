// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Store Management';

  @override
  String get homeTitle => 'Store';

  @override
  String get welcomeMessage => 'Welcome to Store Management';

  @override
  String get login => 'Login';

  @override
  String get logout => 'Logout';

  @override
  String get username => 'Username';

  @override
  String get password => 'Password';

  @override
  String get dashboard => 'Dashboard';

  @override
  String get products => 'Products';

  @override
  String get users => 'Users';

  @override
  String get favorites => 'Favorites';

  @override
  String get carts => 'Carts';

  @override
  String get invoices => 'Invoices';

  @override
  String get tasks => 'Tasks';

  @override
  String get settings => 'Settings';

  @override
  String get search => 'Search';

  @override
  String get loading => 'Loading...';

  @override
  String get save => 'Save';

  @override
  String get cancel => 'Cancel';

  @override
  String get retry => 'Try again';

  @override
  String get delete => 'Delete';

  @override
  String get edit => 'Edit';

  @override
  String get add => 'Add';

  @override
  String get loginComingSoon => 'Login screen under development';

  @override
  String get welcomeBack => 'Welcome back';

  @override
  String get loginSubtitle => 'Sign in to manage your store';

  @override
  String get enterUsername => 'Enter your username';

  @override
  String get enterPassword => 'Enter your password';

  @override
  String get showPassword => 'Show password';

  @override
  String get hidePassword => 'Hide password';

  @override
  String get usernameRequired => 'Please enter your username';

  @override
  String get passwordRequired => 'Please enter your password';

  @override
  String get invalidCredentials => 'Incorrect username or password';

  @override
  String get loginSuccess => 'Login successful';

  @override
  String get loginFailed => 'Unable to log in';

  @override
  String get loggingIn => 'Signing in...';

  @override
  String get logoutSuccess => 'Logout successful';

  @override
  String get logoutConfirmation => 'Are you sure you want to log out?';

  @override
  String get checkingSession => 'Checking session...';

  @override
  String get sessionExpired =>
      'Your session has expired. Please sign in again.';

  @override
  String get sessionRestoreFailed => 'Unable to restore your session';

  @override
  String get initializationFailed => 'Unable to initialize the application';

  @override
  String get connectionError =>
      'Unable to connect to the server. Check your internet connection.';

  @override
  String get timeoutError => 'Request timed out. Please try again.';

  @override
  String get unauthorizedError => 'Please sign in to continue';

  @override
  String get forbiddenError =>
      'You do not have permission to perform this action';

  @override
  String get notFoundError => 'The requested data was not found';

  @override
  String get validationError => 'Please check the entered information';

  @override
  String get rateLimitedError => 'Too many requests. Please try again later.';

  @override
  String get serverError => 'Server error. Please try again later.';

  @override
  String get badCertificateError => 'Unable to verify connection security';

  @override
  String get cancelledError => 'Request cancelled';

  @override
  String get unknownError => 'An unexpected error occurred. Please try again.';

  @override
  String get confirm => 'Confirm';

  @override
  String get close => 'Close';

  @override
  String get yes => 'Yes';

  @override
  String get no => 'No';

  @override
  String get back => 'Back';

  @override
  String get error => 'Error';

  @override
  String get success => 'Success';

  @override
  String get refresh => 'Refresh';

  @override
  String get noData => 'No data available';

  @override
  String get categoryDistribution => 'Products by Category';

  @override
  String get showMore => 'Show more';

  @override
  String get showLess => 'Show less';

  @override
  String get categoryLoadFailed => 'Unable to load categories';

  @override
  String get lowStockProducts => 'Low Stock Products';

  @override
  String get outOfStock => 'Out of stock';

  @override
  String get remainingStock => 'Remaining stock';

  @override
  String get lowStockLoadFailed => 'Unable to load stock data';

  @override
  String get noLowStockProducts => 'All products have sufficient stock';

  @override
  String get tasksSummary => 'Tasks Summary';

  @override
  String get completedTasks => 'Completed Tasks';

  @override
  String get pendingTasks => 'Pending Tasks';

  @override
  String get totalTasks => 'Total Tasks';

  @override
  String get completionRate => 'Completion Rate';

  @override
  String get tasksLoadFailed => 'Unable to load tasks';

  @override
  String get noTasks => 'No tasks available';

  @override
  String get productRating => 'Rating';

  @override
  String get productStock => 'Stock';

  @override
  String get productLowStock => 'Low stock';

  @override
  String get addToFavorites => 'Add to favorites';

  @override
  String get removeFromFavorites => 'Remove from favorites';

  @override
  String get productCategory => 'Category';

  @override
  String get allCategories => 'All categories';

  @override
  String get productSort => 'Sort';

  @override
  String get sortDefault => 'Default order';

  @override
  String get sortNameAsc => 'Name ascending';

  @override
  String get sortNameDesc => 'Name descending';

  @override
  String get sortPriceAsc => 'Price: low to high';

  @override
  String get sortPriceDesc => 'Price: high to low';

  @override
  String get categoryBeauty => 'Beauty';

  @override
  String get categoryFragrances => 'Fragrances';

  @override
  String get categoryFurniture => 'Furniture';

  @override
  String get categoryGroceries => 'Groceries';

  @override
  String get categoryHomeDecoration => 'Home Decoration';

  @override
  String get categoryKitchenAccessories => 'Kitchen Accessories';

  @override
  String get categoryLaptops => 'Laptops';

  @override
  String get categoryMensShirts => 'Men\'s Shirts';

  @override
  String get categoryMensShoes => 'Men\'s Shoes';

  @override
  String get categoryMensWatches => 'Men\'s Watches';

  @override
  String get categoryMobileAccessories => 'Mobile Accessories';

  @override
  String get categoryMotorcycle => 'Motorcycles';

  @override
  String get categorySkinCare => 'Skin Care';

  @override
  String get categorySmartphones => 'Smartphones';

  @override
  String get categorySportsAccessories => 'Sports Accessories';

  @override
  String get categorySunglasses => 'Sunglasses';

  @override
  String get categoryTablets => 'Tablets';

  @override
  String get categoryTops => 'Tops';

  @override
  String get categoryVehicle => 'Vehicles';

  @override
  String get categoryWomensBags => 'Women\'s Bags';

  @override
  String get categoryWomensDresses => 'Women\'s Dresses';

  @override
  String get categoryWomensJewellery => 'Women\'s Jewellery';

  @override
  String get categoryWomensShoes => 'Women\'s Shoes';

  @override
  String get categoryWomensWatches => 'Women\'s Watches';

  @override
  String get clearSearch => 'Clear search';

  @override
  String get clearProductFilters => 'Clear filters';

  @override
  String get productResults => 'Products found';

  @override
  String get loadMoreProducts => 'Load more';

  @override
  String get noProductsFound => 'No products found';

  @override
  String get productDetails => 'Product details';

  @override
  String get productImages => 'Product images';

  @override
  String get productDescription => 'Product description';

  @override
  String get productLocalOnly => 'This product is stored locally';

  @override
  String get confirmDeleteProduct =>
      'Are you sure you want to delete this product?';

  @override
  String get addProduct => 'Add product';

  @override
  String get editProduct => 'Edit product';

  @override
  String get productName => 'Product name';

  @override
  String get productPrice => 'Price';

  @override
  String get productThumbnailUrl => 'Thumbnail URL';

  @override
  String get productImagesUrls => 'Product image URLs';

  @override
  String get productImagesHint => 'Enter one image URL per line';

  @override
  String get productNameRequired => 'Please enter the product name';

  @override
  String get productCategoryRequired => 'Please select a category';

  @override
  String get productPriceInvalid => 'Please enter a valid price';

  @override
  String get productStockInvalid => 'Please enter a valid stock quantity';

  @override
  String get productImageUrlInvalid => 'Please enter a valid image URL';

  @override
  String get productSaving => 'Saving product...';

  @override
  String get userAge => 'Age';

  @override
  String get userGender => 'Gender';

  @override
  String get userRole => 'Role';

  @override
  String get userGenderMale => 'Male';

  @override
  String get userGenderFemale => 'Female';

  @override
  String get userGenderUnspecified => 'Unspecified';

  @override
  String get userRoleAdmin => 'Admin';

  @override
  String get userRoleModerator => 'Moderator';

  @override
  String get userRoleUser => 'User';

  @override
  String get allUserGenders => 'All genders';

  @override
  String get allUserRoles => 'All roles';

  @override
  String get userSort => 'Sort';

  @override
  String get sortAgeAsc => 'Age: youngest first';

  @override
  String get sortAgeDesc => 'Age: oldest first';

  @override
  String get clearUserFilters => 'Clear filters';

  @override
  String get userResults => 'Users found';

  @override
  String get loadMoreUsers => 'Load more';

  @override
  String get noUsersFound => 'No users found';

  @override
  String get userDetails => 'User details';

  @override
  String get userLocalOnly => 'This user is stored locally';

  @override
  String get userPersonalInformation => 'Personal information';

  @override
  String get userContactInformation => 'Contact information';

  @override
  String get userAddress => 'Address';

  @override
  String get userWorkInformation => 'Work information';

  @override
  String get userEmail => 'Email';

  @override
  String get userPhone => 'Phone number';

  @override
  String get userStreet => 'Street';

  @override
  String get userCity => 'City';

  @override
  String get userStateRegion => 'State or region';

  @override
  String get userPostalCode => 'Postal code';

  @override
  String get userCountry => 'Country';

  @override
  String get userCompany => 'Company';

  @override
  String get userJobTitle => 'Job title';

  @override
  String get userDepartment => 'Department';

  @override
  String get confirmDeleteUser => 'Are you sure you want to delete this user?';

  @override
  String get addUser => 'Add user';

  @override
  String get editUser => 'Edit user';

  @override
  String get userFirstName => 'First name';

  @override
  String get userLastName => 'Last name';

  @override
  String get userFirstNameRequired => 'Please enter the first name';

  @override
  String get userLastNameRequired => 'Please enter the last name';

  @override
  String get userEmailInvalid => 'Please enter a valid email address';

  @override
  String get userAgeInvalid => 'Please enter a valid age';

  @override
  String get userImageUrl => 'Profile image URL';

  @override
  String get userImageUrlInvalid => 'Please enter a valid image URL';

  @override
  String get userStateCode => 'State or region code';

  @override
  String get userSaving => 'Saving user...';

  @override
  String get favoriteProductsCount => 'عدد المنتجات المفضلة';

  @override
  String get noFavoritesFound => 'لا توجد منتجات في المفضلة';

  @override
  String get missingFavoriteProducts => 'بعض المنتجات المفضلة لم تعد متاحة';

  @override
  String get removeMissingFavorites => 'إزالة المنتجات غير المتاحة';

  @override
  String get cartCustomer => 'Customer';

  @override
  String get cartSelectCustomer => 'Select customer';

  @override
  String get cartClearCustomer => 'Remove customer';

  @override
  String get cartSelectProduct => 'Add product to cart';

  @override
  String get cartQuantity => 'Quantity';

  @override
  String get cartIncreaseQuantity => 'Increase quantity';

  @override
  String get cartDecreaseQuantity => 'Decrease quantity';

  @override
  String get cartUnitPrice => 'Unit price';

  @override
  String get cartLineTotal => 'Line total';

  @override
  String get cartDiscountedLineTotal => 'Discounted total';

  @override
  String get cartInsufficientStock =>
      'Requested quantity exceeds available stock';

  @override
  String get cartSummary => 'Cart summary';

  @override
  String get cartTotalQuantity => 'Total quantity';

  @override
  String get cartSubtotal => 'Subtotal';

  @override
  String get cartDiscount => 'Discount';

  @override
  String get cartGrandTotal => 'Grand total';

  @override
  String get cartEditDiscount => 'Edit discount';

  @override
  String get cartNoDiscount => 'No discount';

  @override
  String get cartFixedDiscount => 'Fixed discount';

  @override
  String get cartPercentageDiscount => 'Percentage discount';

  @override
  String get cartInvalidDiscount => 'Please enter a valid discount';

  @override
  String get cartTotalsUnavailable =>
      'Unable to calculate totals. Check quantities and discount.';

  @override
  String get cartCreate => 'Create new cart';

  @override
  String get cartEdit => 'Edit cart';

  @override
  String get cartSaveDraft => 'Save draft';

  @override
  String get cartSaving => 'Saving cart...';

  @override
  String get cartSaved => 'Cart saved successfully';

  @override
  String get cartCustomerRequired => 'Please select a customer';

  @override
  String get cartItemsRequired => 'Please add at least one product';

  @override
  String get cartInvalidQuantity => 'Please enter a valid quantity';

  @override
  String get cartAlreadyInvoiced =>
      'This cart has been invoiced and cannot be edited';

  @override
  String get cartCheckStock => 'Check stock';

  @override
  String get cartStockCheckFailed =>
      'Unable to refresh stock. Please try again.';

  @override
  String get cartStockUnknown =>
      'Stock has not been verified for some products';

  @override
  String get cartValidationTitle =>
      'Please complete the following requirements';

  @override
  String get cartDiscardTitle => 'Discard changes?';

  @override
  String get cartDiscardMessage =>
      'You have unsaved changes. Do you want to leave without saving?';

  @override
  String get cartDiscard => 'Discard changes';

  @override
  String get cartNumber => 'Cart';

  @override
  String get cartCustomerId => 'Customer ID';

  @override
  String get cartDraft => 'Local draft';

  @override
  String get cartRemote => 'Remote cart';

  @override
  String get cartInvoiced => 'Invoiced';

  @override
  String get cartUpdatedAt => 'Last updated';

  @override
  String get cartRemoteTab => 'Remote carts';

  @override
  String get cartLocalTab => 'Local carts';

  @override
  String get cartFilterCustomer => 'Filter by customer';

  @override
  String get cartAllCustomers => 'All customers';

  @override
  String get cartAllDrafts => 'All carts';

  @override
  String get cartNoRemote => 'No remote carts found';

  @override
  String get cartNoDrafts => 'No local carts found';

  @override
  String get cartLoadMore => 'Load more carts';

  @override
  String get cartConfirmDelete => 'Are you sure you want to delete this cart?';

  @override
  String get cartDetails => 'Cart details';

  @override
  String get cartCopyToDraft => 'Create local copy';

  @override
  String get cartRemoteReadOnly =>
      'This cart is stored on the server. Create a local copy to edit products, quantities and discounts.';

  @override
  String get invoiceNumber => 'Invoice number';

  @override
  String get invoiceDraft => 'Draft';

  @override
  String get invoiceApproved => 'Approved';

  @override
  String get invoiceCancelled => 'Cancelled';

  @override
  String get invoiceSourceCart => 'Source cart';

  @override
  String get invoiceSummary => 'Invoice summary';

  @override
  String get invoiceSearchHint => 'Search by invoice number or customer name';

  @override
  String get invoiceAllStatuses => 'All statuses';

  @override
  String get invoiceDateFilter => 'Filter by date';

  @override
  String get invoiceClearFilters => 'Clear filters';

  @override
  String get invoiceNoInvoices =>
      'No invoices yet. You can create an invoice from a saved cart.';

  @override
  String get invoiceNoMatches => 'No matching invoices found';

  @override
  String get invoiceCartMustBeSaved =>
      'The cart must be saved before creating an invoice';

  @override
  String get invoiceCartChanged =>
      'The cart has changed. Refresh and try again.';

  @override
  String get invoiceInvalidStatus => 'Cannot change the invoice to this status';

  @override
  String get invoiceDetails => 'Invoice details';

  @override
  String get invoiceDate => 'Issue date';

  @override
  String get invoiceApprove => 'Approve invoice';

  @override
  String get invoiceCancel => 'Cancel invoice';

  @override
  String get invoiceConfirmApprove =>
      'Are you sure you want to approve this invoice?';

  @override
  String get invoiceConfirmCancel =>
      'Are you sure you want to cancel this invoice? This action cannot be undone.';

  @override
  String get invoiceApproveSuccess => 'Invoice approved successfully';

  @override
  String get invoiceCancelSuccess => 'Invoice cancelled successfully';

  @override
  String get invoiceCancelledNotice =>
      'This invoice is cancelled and cannot be approved again';

  @override
  String get cartCreateInvoice => 'Create invoice';

  @override
  String get cartViewInvoice => 'View invoice';

  @override
  String get cartConfirmCreateInvoice =>
      'Create an invoice from this cart? The cart cannot be edited after the invoice is created.';

  @override
  String get cartCreatingInvoice => 'Creating invoice...';

  @override
  String get todoCompleted => 'Completed';

  @override
  String get todoPending => 'Pending';

  @override
  String get todoAssignedUser => 'Assigned user';

  @override
  String get todoUnknownUser => 'Unavailable user';

  @override
  String get todoLocalOnly => 'Local';

  @override
  String get todoMarkCompleted => 'Mark as completed';

  @override
  String get todoMarkPending => 'Mark as pending';

  @override
  String get todoActions => 'Todo actions';

  @override
  String get todoSearchHint => 'Search todos...';

  @override
  String get todoAllTasks => 'All tasks';

  @override
  String get todoAllUsers => 'All users';

  @override
  String get todoFilterUser => 'Filter by user';

  @override
  String get todoClearUserFilter => 'Clear user filter';

  @override
  String get todoClearFilters => 'Clear filters';

  @override
  String get todoResults => 'Results';

  @override
  String get todoAdd => 'Add task';

  @override
  String get todoSelectUser => 'Select user';

  @override
  String get todoConfirmDelete => 'Are you sure you want to delete this task?';

  @override
  String get todoDeleted => 'Task deleted successfully';

  @override
  String get todoMarkedCompleted => 'Task marked as completed';

  @override
  String get todoMarkedPending => 'Task marked as pending';

  @override
  String get todoSaved => 'Task saved successfully';

  @override
  String get todoPartialData =>
      'Unable to load tasks from the server. Only locally saved tasks are displayed.';

  @override
  String get todoAvailableStats => 'Available tasks summary';

  @override
  String get todoNoMatches => 'No tasks match the selected filters';

  @override
  String get todoNoLocalTasks => 'No locally saved tasks';

  @override
  String get todoEdit => 'Edit task';

  @override
  String get todoTitle => 'Task description';

  @override
  String get todoTitleHint => 'Enter the task description';

  @override
  String get todoTitleRequired => 'Please enter the task description';

  @override
  String get todoUserRequired => 'Please select a user';

  @override
  String get todoStatus => 'Task status';

  @override
  String get todoSaving => 'Saving task...';

  @override
  String get todoDiscardTitle => 'Discard changes';

  @override
  String get todoDiscardMessage =>
      'You have unsaved changes. Do you want to discard them?';

  @override
  String get todoDiscard => 'Discard changes';

  @override
  String get settingsLanguage => 'App language';

  @override
  String get settingsTheme => 'App appearance';

  @override
  String get settingsThemeSystem => 'System default';

  @override
  String get settingsThemeLight => 'Light mode';

  @override
  String get settingsThemeDark => 'Dark mode';

  @override
  String get settingsTextSize => 'Text size';

  @override
  String get settingsTextSizeSmall => 'Small';

  @override
  String get settingsTextSizeNormal => 'Normal';

  @override
  String get settingsTextSizeLarge => 'Large';

  @override
  String get settingsTextSizeExtraLarge => 'Extra large';

  @override
  String get settingsTextPreview =>
      'This is an example of the application\'s text size.';

  @override
  String get settingsSaved => 'Settings saved successfully';

  @override
  String get settingsSaveFailed => 'Unable to save settings';

  @override
  String get settingsLoadFailed => 'Unable to load saved settings';

  @override
  String get settingsAbout => 'About application';

  @override
  String get aboutVersion => 'Version';

  @override
  String get aboutDescription =>
      'An application for managing products, users, favorites, carts, invoices and tasks, with Arabic and English language support.';

  @override
  String get aboutTechnologies => 'Technologies used';

  @override
  String get aboutFramework => 'Framework';

  @override
  String get aboutStateManagement => 'State management';

  @override
  String get aboutNetworking => 'Networking';

  @override
  String get aboutLocalDatabase => 'Local database';

  @override
  String get aboutPreferences => 'Preferences';

  @override
  String get aboutSecureStorage => 'Secure storage';

  @override
  String get aboutDataSource => 'Data source';

  @override
  String get aboutDataNotice =>
      'The application uses sample data from DummyJSON and stores changes locally.';

  @override
  String get aboutLicenses => 'Open-source licenses';

  @override
  String get dashboardStaleData => 'Previous data';
}
