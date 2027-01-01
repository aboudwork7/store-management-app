import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Store Management'**
  String get appTitle;

  /// No description provided for @homeTitle.
  ///
  /// In en, this message translates to:
  /// **'Store'**
  String get homeTitle;

  /// No description provided for @welcomeMessage.
  ///
  /// In en, this message translates to:
  /// **'Welcome to Store Management'**
  String get welcomeMessage;

  /// No description provided for @login.
  ///
  /// In en, this message translates to:
  /// **'Login'**
  String get login;

  /// No description provided for @logout.
  ///
  /// In en, this message translates to:
  /// **'Logout'**
  String get logout;

  /// No description provided for @username.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get username;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @dashboard.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get dashboard;

  /// No description provided for @products.
  ///
  /// In en, this message translates to:
  /// **'Products'**
  String get products;

  /// No description provided for @users.
  ///
  /// In en, this message translates to:
  /// **'Users'**
  String get users;

  /// No description provided for @favorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get favorites;

  /// No description provided for @carts.
  ///
  /// In en, this message translates to:
  /// **'Carts'**
  String get carts;

  /// No description provided for @invoices.
  ///
  /// In en, this message translates to:
  /// **'Invoices'**
  String get invoices;

  /// No description provided for @tasks.
  ///
  /// In en, this message translates to:
  /// **'Tasks'**
  String get tasks;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading...'**
  String get loading;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get retry;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @add.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get add;

  /// No description provided for @loginComingSoon.
  ///
  /// In en, this message translates to:
  /// **'Login screen under development'**
  String get loginComingSoon;

  /// No description provided for @welcomeBack.
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get welcomeBack;

  /// No description provided for @loginSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to manage your store'**
  String get loginSubtitle;

  /// No description provided for @enterUsername.
  ///
  /// In en, this message translates to:
  /// **'Enter your username'**
  String get enterUsername;

  /// No description provided for @enterPassword.
  ///
  /// In en, this message translates to:
  /// **'Enter your password'**
  String get enterPassword;

  /// No description provided for @showPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get hidePassword;

  /// No description provided for @usernameRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter your username'**
  String get usernameRequired;

  /// No description provided for @passwordRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter your password'**
  String get passwordRequired;

  /// No description provided for @invalidCredentials.
  ///
  /// In en, this message translates to:
  /// **'Incorrect username or password'**
  String get invalidCredentials;

  /// No description provided for @loginSuccess.
  ///
  /// In en, this message translates to:
  /// **'Login successful'**
  String get loginSuccess;

  /// No description provided for @loginFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to log in'**
  String get loginFailed;

  /// No description provided for @loggingIn.
  ///
  /// In en, this message translates to:
  /// **'Signing in...'**
  String get loggingIn;

  /// No description provided for @logoutSuccess.
  ///
  /// In en, this message translates to:
  /// **'Logout successful'**
  String get logoutSuccess;

  /// No description provided for @logoutConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to log out?'**
  String get logoutConfirmation;

  /// No description provided for @checkingSession.
  ///
  /// In en, this message translates to:
  /// **'Checking session...'**
  String get checkingSession;

  /// No description provided for @sessionExpired.
  ///
  /// In en, this message translates to:
  /// **'Your session has expired. Please sign in again.'**
  String get sessionExpired;

  /// No description provided for @sessionRestoreFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to restore your session'**
  String get sessionRestoreFailed;

  /// No description provided for @initializationFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to initialize the application'**
  String get initializationFailed;

  /// No description provided for @connectionError.
  ///
  /// In en, this message translates to:
  /// **'Unable to connect to the server. Check your internet connection.'**
  String get connectionError;

  /// No description provided for @timeoutError.
  ///
  /// In en, this message translates to:
  /// **'Request timed out. Please try again.'**
  String get timeoutError;

  /// No description provided for @unauthorizedError.
  ///
  /// In en, this message translates to:
  /// **'Please sign in to continue'**
  String get unauthorizedError;

  /// No description provided for @forbiddenError.
  ///
  /// In en, this message translates to:
  /// **'You do not have permission to perform this action'**
  String get forbiddenError;

  /// No description provided for @notFoundError.
  ///
  /// In en, this message translates to:
  /// **'The requested data was not found'**
  String get notFoundError;

  /// No description provided for @validationError.
  ///
  /// In en, this message translates to:
  /// **'Please check the entered information'**
  String get validationError;

  /// No description provided for @rateLimitedError.
  ///
  /// In en, this message translates to:
  /// **'Too many requests. Please try again later.'**
  String get rateLimitedError;

  /// No description provided for @serverError.
  ///
  /// In en, this message translates to:
  /// **'Server error. Please try again later.'**
  String get serverError;

  /// No description provided for @badCertificateError.
  ///
  /// In en, this message translates to:
  /// **'Unable to verify connection security'**
  String get badCertificateError;

  /// No description provided for @cancelledError.
  ///
  /// In en, this message translates to:
  /// **'Request cancelled'**
  String get cancelledError;

  /// No description provided for @unknownError.
  ///
  /// In en, this message translates to:
  /// **'An unexpected error occurred. Please try again.'**
  String get unknownError;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @yes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get yes;

  /// No description provided for @no.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get no;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @error.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get error;

  /// No description provided for @success.
  ///
  /// In en, this message translates to:
  /// **'Success'**
  String get success;

  /// No description provided for @refresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refresh;

  /// No description provided for @noData.
  ///
  /// In en, this message translates to:
  /// **'No data available'**
  String get noData;

  /// No description provided for @categoryDistribution.
  ///
  /// In en, this message translates to:
  /// **'Products by Category'**
  String get categoryDistribution;

  /// No description provided for @showMore.
  ///
  /// In en, this message translates to:
  /// **'Show more'**
  String get showMore;

  /// No description provided for @showLess.
  ///
  /// In en, this message translates to:
  /// **'Show less'**
  String get showLess;

  /// No description provided for @categoryLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to load categories'**
  String get categoryLoadFailed;

  /// No description provided for @lowStockProducts.
  ///
  /// In en, this message translates to:
  /// **'Low Stock Products'**
  String get lowStockProducts;

  /// No description provided for @outOfStock.
  ///
  /// In en, this message translates to:
  /// **'Out of stock'**
  String get outOfStock;

  /// No description provided for @remainingStock.
  ///
  /// In en, this message translates to:
  /// **'Remaining stock'**
  String get remainingStock;

  /// No description provided for @lowStockLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to load stock data'**
  String get lowStockLoadFailed;

  /// No description provided for @noLowStockProducts.
  ///
  /// In en, this message translates to:
  /// **'All products have sufficient stock'**
  String get noLowStockProducts;

  /// No description provided for @tasksSummary.
  ///
  /// In en, this message translates to:
  /// **'Tasks Summary'**
  String get tasksSummary;

  /// No description provided for @completedTasks.
  ///
  /// In en, this message translates to:
  /// **'Completed Tasks'**
  String get completedTasks;

  /// No description provided for @pendingTasks.
  ///
  /// In en, this message translates to:
  /// **'Pending Tasks'**
  String get pendingTasks;

  /// No description provided for @totalTasks.
  ///
  /// In en, this message translates to:
  /// **'Total Tasks'**
  String get totalTasks;

  /// No description provided for @completionRate.
  ///
  /// In en, this message translates to:
  /// **'Completion Rate'**
  String get completionRate;

  /// No description provided for @tasksLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to load tasks'**
  String get tasksLoadFailed;

  /// No description provided for @noTasks.
  ///
  /// In en, this message translates to:
  /// **'No tasks available'**
  String get noTasks;

  /// No description provided for @productRating.
  ///
  /// In en, this message translates to:
  /// **'Rating'**
  String get productRating;

  /// No description provided for @productStock.
  ///
  /// In en, this message translates to:
  /// **'Stock'**
  String get productStock;

  /// No description provided for @productLowStock.
  ///
  /// In en, this message translates to:
  /// **'Low stock'**
  String get productLowStock;

  /// No description provided for @addToFavorites.
  ///
  /// In en, this message translates to:
  /// **'Add to favorites'**
  String get addToFavorites;

  /// No description provided for @removeFromFavorites.
  ///
  /// In en, this message translates to:
  /// **'Remove from favorites'**
  String get removeFromFavorites;

  /// No description provided for @productCategory.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get productCategory;

  /// No description provided for @allCategories.
  ///
  /// In en, this message translates to:
  /// **'All categories'**
  String get allCategories;

  /// No description provided for @productSort.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get productSort;

  /// No description provided for @sortDefault.
  ///
  /// In en, this message translates to:
  /// **'Default order'**
  String get sortDefault;

  /// No description provided for @sortNameAsc.
  ///
  /// In en, this message translates to:
  /// **'Name ascending'**
  String get sortNameAsc;

  /// No description provided for @sortNameDesc.
  ///
  /// In en, this message translates to:
  /// **'Name descending'**
  String get sortNameDesc;

  /// No description provided for @sortPriceAsc.
  ///
  /// In en, this message translates to:
  /// **'Price: low to high'**
  String get sortPriceAsc;

  /// No description provided for @sortPriceDesc.
  ///
  /// In en, this message translates to:
  /// **'Price: high to low'**
  String get sortPriceDesc;

  /// No description provided for @categoryBeauty.
  ///
  /// In en, this message translates to:
  /// **'Beauty'**
  String get categoryBeauty;

  /// No description provided for @categoryFragrances.
  ///
  /// In en, this message translates to:
  /// **'Fragrances'**
  String get categoryFragrances;

  /// No description provided for @categoryFurniture.
  ///
  /// In en, this message translates to:
  /// **'Furniture'**
  String get categoryFurniture;

  /// No description provided for @categoryGroceries.
  ///
  /// In en, this message translates to:
  /// **'Groceries'**
  String get categoryGroceries;

  /// No description provided for @categoryHomeDecoration.
  ///
  /// In en, this message translates to:
  /// **'Home Decoration'**
  String get categoryHomeDecoration;

  /// No description provided for @categoryKitchenAccessories.
  ///
  /// In en, this message translates to:
  /// **'Kitchen Accessories'**
  String get categoryKitchenAccessories;

  /// No description provided for @categoryLaptops.
  ///
  /// In en, this message translates to:
  /// **'Laptops'**
  String get categoryLaptops;

  /// No description provided for @categoryMensShirts.
  ///
  /// In en, this message translates to:
  /// **'Men\'s Shirts'**
  String get categoryMensShirts;

  /// No description provided for @categoryMensShoes.
  ///
  /// In en, this message translates to:
  /// **'Men\'s Shoes'**
  String get categoryMensShoes;

  /// No description provided for @categoryMensWatches.
  ///
  /// In en, this message translates to:
  /// **'Men\'s Watches'**
  String get categoryMensWatches;

  /// No description provided for @categoryMobileAccessories.
  ///
  /// In en, this message translates to:
  /// **'Mobile Accessories'**
  String get categoryMobileAccessories;

  /// No description provided for @categoryMotorcycle.
  ///
  /// In en, this message translates to:
  /// **'Motorcycles'**
  String get categoryMotorcycle;

  /// No description provided for @categorySkinCare.
  ///
  /// In en, this message translates to:
  /// **'Skin Care'**
  String get categorySkinCare;

  /// No description provided for @categorySmartphones.
  ///
  /// In en, this message translates to:
  /// **'Smartphones'**
  String get categorySmartphones;

  /// No description provided for @categorySportsAccessories.
  ///
  /// In en, this message translates to:
  /// **'Sports Accessories'**
  String get categorySportsAccessories;

  /// No description provided for @categorySunglasses.
  ///
  /// In en, this message translates to:
  /// **'Sunglasses'**
  String get categorySunglasses;

  /// No description provided for @categoryTablets.
  ///
  /// In en, this message translates to:
  /// **'Tablets'**
  String get categoryTablets;

  /// No description provided for @categoryTops.
  ///
  /// In en, this message translates to:
  /// **'Tops'**
  String get categoryTops;

  /// No description provided for @categoryVehicle.
  ///
  /// In en, this message translates to:
  /// **'Vehicles'**
  String get categoryVehicle;

  /// No description provided for @categoryWomensBags.
  ///
  /// In en, this message translates to:
  /// **'Women\'s Bags'**
  String get categoryWomensBags;

  /// No description provided for @categoryWomensDresses.
  ///
  /// In en, this message translates to:
  /// **'Women\'s Dresses'**
  String get categoryWomensDresses;

  /// No description provided for @categoryWomensJewellery.
  ///
  /// In en, this message translates to:
  /// **'Women\'s Jewellery'**
  String get categoryWomensJewellery;

  /// No description provided for @categoryWomensShoes.
  ///
  /// In en, this message translates to:
  /// **'Women\'s Shoes'**
  String get categoryWomensShoes;

  /// No description provided for @categoryWomensWatches.
  ///
  /// In en, this message translates to:
  /// **'Women\'s Watches'**
  String get categoryWomensWatches;

  /// No description provided for @clearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get clearSearch;

  /// No description provided for @clearProductFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get clearProductFilters;

  /// No description provided for @productResults.
  ///
  /// In en, this message translates to:
  /// **'Products found'**
  String get productResults;

  /// No description provided for @loadMoreProducts.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get loadMoreProducts;

  /// No description provided for @noProductsFound.
  ///
  /// In en, this message translates to:
  /// **'No products found'**
  String get noProductsFound;

  /// No description provided for @productDetails.
  ///
  /// In en, this message translates to:
  /// **'Product details'**
  String get productDetails;

  /// No description provided for @productImages.
  ///
  /// In en, this message translates to:
  /// **'Product images'**
  String get productImages;

  /// No description provided for @productDescription.
  ///
  /// In en, this message translates to:
  /// **'Product description'**
  String get productDescription;

  /// No description provided for @productLocalOnly.
  ///
  /// In en, this message translates to:
  /// **'This product is stored locally'**
  String get productLocalOnly;

  /// No description provided for @confirmDeleteProduct.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this product?'**
  String get confirmDeleteProduct;

  /// No description provided for @addProduct.
  ///
  /// In en, this message translates to:
  /// **'Add product'**
  String get addProduct;

  /// No description provided for @editProduct.
  ///
  /// In en, this message translates to:
  /// **'Edit product'**
  String get editProduct;

  /// No description provided for @productName.
  ///
  /// In en, this message translates to:
  /// **'Product name'**
  String get productName;

  /// No description provided for @productPrice.
  ///
  /// In en, this message translates to:
  /// **'Price'**
  String get productPrice;

  /// No description provided for @productThumbnailUrl.
  ///
  /// In en, this message translates to:
  /// **'Thumbnail URL'**
  String get productThumbnailUrl;

  /// No description provided for @productImagesUrls.
  ///
  /// In en, this message translates to:
  /// **'Product image URLs'**
  String get productImagesUrls;

  /// No description provided for @productImagesHint.
  ///
  /// In en, this message translates to:
  /// **'Enter one image URL per line'**
  String get productImagesHint;

  /// No description provided for @productNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter the product name'**
  String get productNameRequired;

  /// No description provided for @productCategoryRequired.
  ///
  /// In en, this message translates to:
  /// **'Please select a category'**
  String get productCategoryRequired;

  /// No description provided for @productPriceInvalid.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid price'**
  String get productPriceInvalid;

  /// No description provided for @productStockInvalid.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid stock quantity'**
  String get productStockInvalid;

  /// No description provided for @productImageUrlInvalid.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid image URL'**
  String get productImageUrlInvalid;

  /// No description provided for @productSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving product...'**
  String get productSaving;

  /// No description provided for @userAge.
  ///
  /// In en, this message translates to:
  /// **'Age'**
  String get userAge;

  /// No description provided for @userGender.
  ///
  /// In en, this message translates to:
  /// **'Gender'**
  String get userGender;

  /// No description provided for @userRole.
  ///
  /// In en, this message translates to:
  /// **'Role'**
  String get userRole;

  /// No description provided for @userGenderMale.
  ///
  /// In en, this message translates to:
  /// **'Male'**
  String get userGenderMale;

  /// No description provided for @userGenderFemale.
  ///
  /// In en, this message translates to:
  /// **'Female'**
  String get userGenderFemale;

  /// No description provided for @userGenderUnspecified.
  ///
  /// In en, this message translates to:
  /// **'Unspecified'**
  String get userGenderUnspecified;

  /// No description provided for @userRoleAdmin.
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get userRoleAdmin;

  /// No description provided for @userRoleModerator.
  ///
  /// In en, this message translates to:
  /// **'Moderator'**
  String get userRoleModerator;

  /// No description provided for @userRoleUser.
  ///
  /// In en, this message translates to:
  /// **'User'**
  String get userRoleUser;

  /// No description provided for @allUserGenders.
  ///
  /// In en, this message translates to:
  /// **'All genders'**
  String get allUserGenders;

  /// No description provided for @allUserRoles.
  ///
  /// In en, this message translates to:
  /// **'All roles'**
  String get allUserRoles;

  /// No description provided for @userSort.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get userSort;

  /// No description provided for @sortAgeAsc.
  ///
  /// In en, this message translates to:
  /// **'Age: youngest first'**
  String get sortAgeAsc;

  /// No description provided for @sortAgeDesc.
  ///
  /// In en, this message translates to:
  /// **'Age: oldest first'**
  String get sortAgeDesc;

  /// No description provided for @clearUserFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get clearUserFilters;

  /// No description provided for @userResults.
  ///
  /// In en, this message translates to:
  /// **'Users found'**
  String get userResults;

  /// No description provided for @loadMoreUsers.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get loadMoreUsers;

  /// No description provided for @noUsersFound.
  ///
  /// In en, this message translates to:
  /// **'No users found'**
  String get noUsersFound;

  /// No description provided for @userDetails.
  ///
  /// In en, this message translates to:
  /// **'User details'**
  String get userDetails;

  /// No description provided for @userLocalOnly.
  ///
  /// In en, this message translates to:
  /// **'This user is stored locally'**
  String get userLocalOnly;

  /// No description provided for @userPersonalInformation.
  ///
  /// In en, this message translates to:
  /// **'Personal information'**
  String get userPersonalInformation;

  /// No description provided for @userContactInformation.
  ///
  /// In en, this message translates to:
  /// **'Contact information'**
  String get userContactInformation;

  /// No description provided for @userAddress.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get userAddress;

  /// No description provided for @userWorkInformation.
  ///
  /// In en, this message translates to:
  /// **'Work information'**
  String get userWorkInformation;

  /// No description provided for @userEmail.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get userEmail;

  /// No description provided for @userPhone.
  ///
  /// In en, this message translates to:
  /// **'Phone number'**
  String get userPhone;

  /// No description provided for @userStreet.
  ///
  /// In en, this message translates to:
  /// **'Street'**
  String get userStreet;

  /// No description provided for @userCity.
  ///
  /// In en, this message translates to:
  /// **'City'**
  String get userCity;

  /// No description provided for @userStateRegion.
  ///
  /// In en, this message translates to:
  /// **'State or region'**
  String get userStateRegion;

  /// No description provided for @userPostalCode.
  ///
  /// In en, this message translates to:
  /// **'Postal code'**
  String get userPostalCode;

  /// No description provided for @userCountry.
  ///
  /// In en, this message translates to:
  /// **'Country'**
  String get userCountry;

  /// No description provided for @userCompany.
  ///
  /// In en, this message translates to:
  /// **'Company'**
  String get userCompany;

  /// No description provided for @userJobTitle.
  ///
  /// In en, this message translates to:
  /// **'Job title'**
  String get userJobTitle;

  /// No description provided for @userDepartment.
  ///
  /// In en, this message translates to:
  /// **'Department'**
  String get userDepartment;

  /// No description provided for @confirmDeleteUser.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this user?'**
  String get confirmDeleteUser;

  /// No description provided for @addUser.
  ///
  /// In en, this message translates to:
  /// **'Add user'**
  String get addUser;

  /// No description provided for @editUser.
  ///
  /// In en, this message translates to:
  /// **'Edit user'**
  String get editUser;

  /// No description provided for @userFirstName.
  ///
  /// In en, this message translates to:
  /// **'First name'**
  String get userFirstName;

  /// No description provided for @userLastName.
  ///
  /// In en, this message translates to:
  /// **'Last name'**
  String get userLastName;

  /// No description provided for @userFirstNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter the first name'**
  String get userFirstNameRequired;

  /// No description provided for @userLastNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter the last name'**
  String get userLastNameRequired;

  /// No description provided for @userEmailInvalid.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid email address'**
  String get userEmailInvalid;

  /// No description provided for @userAgeInvalid.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid age'**
  String get userAgeInvalid;

  /// No description provided for @userImageUrl.
  ///
  /// In en, this message translates to:
  /// **'Profile image URL'**
  String get userImageUrl;

  /// No description provided for @userImageUrlInvalid.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid image URL'**
  String get userImageUrlInvalid;

  /// No description provided for @userStateCode.
  ///
  /// In en, this message translates to:
  /// **'State or region code'**
  String get userStateCode;

  /// No description provided for @userSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving user...'**
  String get userSaving;

  /// No description provided for @favoriteProductsCount.
  ///
  /// In en, this message translates to:
  /// **'عدد المنتجات المفضلة'**
  String get favoriteProductsCount;

  /// No description provided for @noFavoritesFound.
  ///
  /// In en, this message translates to:
  /// **'لا توجد منتجات في المفضلة'**
  String get noFavoritesFound;

  /// No description provided for @missingFavoriteProducts.
  ///
  /// In en, this message translates to:
  /// **'بعض المنتجات المفضلة لم تعد متاحة'**
  String get missingFavoriteProducts;

  /// No description provided for @removeMissingFavorites.
  ///
  /// In en, this message translates to:
  /// **'إزالة المنتجات غير المتاحة'**
  String get removeMissingFavorites;

  /// No description provided for @cartCustomer.
  ///
  /// In en, this message translates to:
  /// **'Customer'**
  String get cartCustomer;

  /// No description provided for @cartSelectCustomer.
  ///
  /// In en, this message translates to:
  /// **'Select customer'**
  String get cartSelectCustomer;

  /// No description provided for @cartClearCustomer.
  ///
  /// In en, this message translates to:
  /// **'Remove customer'**
  String get cartClearCustomer;

  /// No description provided for @cartSelectProduct.
  ///
  /// In en, this message translates to:
  /// **'Add product to cart'**
  String get cartSelectProduct;

  /// No description provided for @cartQuantity.
  ///
  /// In en, this message translates to:
  /// **'Quantity'**
  String get cartQuantity;

  /// No description provided for @cartIncreaseQuantity.
  ///
  /// In en, this message translates to:
  /// **'Increase quantity'**
  String get cartIncreaseQuantity;

  /// No description provided for @cartDecreaseQuantity.
  ///
  /// In en, this message translates to:
  /// **'Decrease quantity'**
  String get cartDecreaseQuantity;

  /// No description provided for @cartUnitPrice.
  ///
  /// In en, this message translates to:
  /// **'Unit price'**
  String get cartUnitPrice;

  /// No description provided for @cartLineTotal.
  ///
  /// In en, this message translates to:
  /// **'Line total'**
  String get cartLineTotal;

  /// No description provided for @cartDiscountedLineTotal.
  ///
  /// In en, this message translates to:
  /// **'Discounted total'**
  String get cartDiscountedLineTotal;

  /// No description provided for @cartInsufficientStock.
  ///
  /// In en, this message translates to:
  /// **'Requested quantity exceeds available stock'**
  String get cartInsufficientStock;

  /// No description provided for @cartSummary.
  ///
  /// In en, this message translates to:
  /// **'Cart summary'**
  String get cartSummary;

  /// No description provided for @cartTotalQuantity.
  ///
  /// In en, this message translates to:
  /// **'Total quantity'**
  String get cartTotalQuantity;

  /// No description provided for @cartSubtotal.
  ///
  /// In en, this message translates to:
  /// **'Subtotal'**
  String get cartSubtotal;

  /// No description provided for @cartDiscount.
  ///
  /// In en, this message translates to:
  /// **'Discount'**
  String get cartDiscount;

  /// No description provided for @cartGrandTotal.
  ///
  /// In en, this message translates to:
  /// **'Grand total'**
  String get cartGrandTotal;

  /// No description provided for @cartEditDiscount.
  ///
  /// In en, this message translates to:
  /// **'Edit discount'**
  String get cartEditDiscount;

  /// No description provided for @cartNoDiscount.
  ///
  /// In en, this message translates to:
  /// **'No discount'**
  String get cartNoDiscount;

  /// No description provided for @cartFixedDiscount.
  ///
  /// In en, this message translates to:
  /// **'Fixed discount'**
  String get cartFixedDiscount;

  /// No description provided for @cartPercentageDiscount.
  ///
  /// In en, this message translates to:
  /// **'Percentage discount'**
  String get cartPercentageDiscount;

  /// No description provided for @cartInvalidDiscount.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid discount'**
  String get cartInvalidDiscount;

  /// No description provided for @cartTotalsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unable to calculate totals. Check quantities and discount.'**
  String get cartTotalsUnavailable;

  /// No description provided for @cartCreate.
  ///
  /// In en, this message translates to:
  /// **'Create new cart'**
  String get cartCreate;

  /// No description provided for @cartEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit cart'**
  String get cartEdit;

  /// No description provided for @cartSaveDraft.
  ///
  /// In en, this message translates to:
  /// **'Save draft'**
  String get cartSaveDraft;

  /// No description provided for @cartSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving cart...'**
  String get cartSaving;

  /// No description provided for @cartSaved.
  ///
  /// In en, this message translates to:
  /// **'Cart saved successfully'**
  String get cartSaved;

  /// No description provided for @cartCustomerRequired.
  ///
  /// In en, this message translates to:
  /// **'Please select a customer'**
  String get cartCustomerRequired;

  /// No description provided for @cartItemsRequired.
  ///
  /// In en, this message translates to:
  /// **'Please add at least one product'**
  String get cartItemsRequired;

  /// No description provided for @cartInvalidQuantity.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid quantity'**
  String get cartInvalidQuantity;

  /// No description provided for @cartAlreadyInvoiced.
  ///
  /// In en, this message translates to:
  /// **'This cart has been invoiced and cannot be edited'**
  String get cartAlreadyInvoiced;

  /// No description provided for @cartCheckStock.
  ///
  /// In en, this message translates to:
  /// **'Check stock'**
  String get cartCheckStock;

  /// No description provided for @cartStockCheckFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to refresh stock. Please try again.'**
  String get cartStockCheckFailed;

  /// No description provided for @cartStockUnknown.
  ///
  /// In en, this message translates to:
  /// **'Stock has not been verified for some products'**
  String get cartStockUnknown;

  /// No description provided for @cartValidationTitle.
  ///
  /// In en, this message translates to:
  /// **'Please complete the following requirements'**
  String get cartValidationTitle;

  /// No description provided for @cartDiscardTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard changes?'**
  String get cartDiscardTitle;

  /// No description provided for @cartDiscardMessage.
  ///
  /// In en, this message translates to:
  /// **'You have unsaved changes. Do you want to leave without saving?'**
  String get cartDiscardMessage;

  /// No description provided for @cartDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard changes'**
  String get cartDiscard;

  /// No description provided for @cartNumber.
  ///
  /// In en, this message translates to:
  /// **'Cart'**
  String get cartNumber;

  /// No description provided for @cartCustomerId.
  ///
  /// In en, this message translates to:
  /// **'Customer ID'**
  String get cartCustomerId;

  /// No description provided for @cartDraft.
  ///
  /// In en, this message translates to:
  /// **'Local draft'**
  String get cartDraft;

  /// No description provided for @cartRemote.
  ///
  /// In en, this message translates to:
  /// **'Remote cart'**
  String get cartRemote;

  /// No description provided for @cartInvoiced.
  ///
  /// In en, this message translates to:
  /// **'Invoiced'**
  String get cartInvoiced;

  /// No description provided for @cartUpdatedAt.
  ///
  /// In en, this message translates to:
  /// **'Last updated'**
  String get cartUpdatedAt;

  /// No description provided for @cartRemoteTab.
  ///
  /// In en, this message translates to:
  /// **'Remote carts'**
  String get cartRemoteTab;

  /// No description provided for @cartLocalTab.
  ///
  /// In en, this message translates to:
  /// **'Local carts'**
  String get cartLocalTab;

  /// No description provided for @cartFilterCustomer.
  ///
  /// In en, this message translates to:
  /// **'Filter by customer'**
  String get cartFilterCustomer;

  /// No description provided for @cartAllCustomers.
  ///
  /// In en, this message translates to:
  /// **'All customers'**
  String get cartAllCustomers;

  /// No description provided for @cartAllDrafts.
  ///
  /// In en, this message translates to:
  /// **'All carts'**
  String get cartAllDrafts;

  /// No description provided for @cartNoRemote.
  ///
  /// In en, this message translates to:
  /// **'No remote carts found'**
  String get cartNoRemote;

  /// No description provided for @cartNoDrafts.
  ///
  /// In en, this message translates to:
  /// **'No local carts found'**
  String get cartNoDrafts;

  /// No description provided for @cartLoadMore.
  ///
  /// In en, this message translates to:
  /// **'Load more carts'**
  String get cartLoadMore;

  /// No description provided for @cartConfirmDelete.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this cart?'**
  String get cartConfirmDelete;

  /// No description provided for @cartDetails.
  ///
  /// In en, this message translates to:
  /// **'Cart details'**
  String get cartDetails;

  /// No description provided for @cartCopyToDraft.
  ///
  /// In en, this message translates to:
  /// **'Create local copy'**
  String get cartCopyToDraft;

  /// No description provided for @cartRemoteReadOnly.
  ///
  /// In en, this message translates to:
  /// **'This cart is stored on the server. Create a local copy to edit products, quantities and discounts.'**
  String get cartRemoteReadOnly;

  /// No description provided for @invoiceNumber.
  ///
  /// In en, this message translates to:
  /// **'Invoice number'**
  String get invoiceNumber;

  /// No description provided for @invoiceDraft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get invoiceDraft;

  /// No description provided for @invoiceApproved.
  ///
  /// In en, this message translates to:
  /// **'Approved'**
  String get invoiceApproved;

  /// No description provided for @invoiceCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get invoiceCancelled;

  /// No description provided for @invoiceSourceCart.
  ///
  /// In en, this message translates to:
  /// **'Source cart'**
  String get invoiceSourceCart;

  /// No description provided for @invoiceSummary.
  ///
  /// In en, this message translates to:
  /// **'Invoice summary'**
  String get invoiceSummary;

  /// No description provided for @invoiceSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search by invoice number or customer name'**
  String get invoiceSearchHint;

  /// No description provided for @invoiceAllStatuses.
  ///
  /// In en, this message translates to:
  /// **'All statuses'**
  String get invoiceAllStatuses;

  /// No description provided for @invoiceDateFilter.
  ///
  /// In en, this message translates to:
  /// **'Filter by date'**
  String get invoiceDateFilter;

  /// No description provided for @invoiceClearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get invoiceClearFilters;

  /// No description provided for @invoiceNoInvoices.
  ///
  /// In en, this message translates to:
  /// **'No invoices yet. You can create an invoice from a saved cart.'**
  String get invoiceNoInvoices;

  /// No description provided for @invoiceNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No matching invoices found'**
  String get invoiceNoMatches;

  /// No description provided for @invoiceCartMustBeSaved.
  ///
  /// In en, this message translates to:
  /// **'The cart must be saved before creating an invoice'**
  String get invoiceCartMustBeSaved;

  /// No description provided for @invoiceCartChanged.
  ///
  /// In en, this message translates to:
  /// **'The cart has changed. Refresh and try again.'**
  String get invoiceCartChanged;

  /// No description provided for @invoiceInvalidStatus.
  ///
  /// In en, this message translates to:
  /// **'Cannot change the invoice to this status'**
  String get invoiceInvalidStatus;

  /// No description provided for @invoiceDetails.
  ///
  /// In en, this message translates to:
  /// **'Invoice details'**
  String get invoiceDetails;

  /// No description provided for @invoiceDate.
  ///
  /// In en, this message translates to:
  /// **'Issue date'**
  String get invoiceDate;

  /// No description provided for @invoiceApprove.
  ///
  /// In en, this message translates to:
  /// **'Approve invoice'**
  String get invoiceApprove;

  /// No description provided for @invoiceCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel invoice'**
  String get invoiceCancel;

  /// No description provided for @invoiceConfirmApprove.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to approve this invoice?'**
  String get invoiceConfirmApprove;

  /// No description provided for @invoiceConfirmCancel.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to cancel this invoice? This action cannot be undone.'**
  String get invoiceConfirmCancel;

  /// No description provided for @invoiceApproveSuccess.
  ///
  /// In en, this message translates to:
  /// **'Invoice approved successfully'**
  String get invoiceApproveSuccess;

  /// No description provided for @invoiceCancelSuccess.
  ///
  /// In en, this message translates to:
  /// **'Invoice cancelled successfully'**
  String get invoiceCancelSuccess;

  /// No description provided for @invoiceCancelledNotice.
  ///
  /// In en, this message translates to:
  /// **'This invoice is cancelled and cannot be approved again'**
  String get invoiceCancelledNotice;

  /// No description provided for @cartCreateInvoice.
  ///
  /// In en, this message translates to:
  /// **'Create invoice'**
  String get cartCreateInvoice;

  /// No description provided for @cartViewInvoice.
  ///
  /// In en, this message translates to:
  /// **'View invoice'**
  String get cartViewInvoice;

  /// No description provided for @cartConfirmCreateInvoice.
  ///
  /// In en, this message translates to:
  /// **'Create an invoice from this cart? The cart cannot be edited after the invoice is created.'**
  String get cartConfirmCreateInvoice;

  /// No description provided for @cartCreatingInvoice.
  ///
  /// In en, this message translates to:
  /// **'Creating invoice...'**
  String get cartCreatingInvoice;

  /// No description provided for @todoCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get todoCompleted;

  /// No description provided for @todoPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get todoPending;

  /// No description provided for @todoAssignedUser.
  ///
  /// In en, this message translates to:
  /// **'Assigned user'**
  String get todoAssignedUser;

  /// No description provided for @todoUnknownUser.
  ///
  /// In en, this message translates to:
  /// **'Unavailable user'**
  String get todoUnknownUser;

  /// No description provided for @todoLocalOnly.
  ///
  /// In en, this message translates to:
  /// **'Local'**
  String get todoLocalOnly;

  /// No description provided for @todoMarkCompleted.
  ///
  /// In en, this message translates to:
  /// **'Mark as completed'**
  String get todoMarkCompleted;

  /// No description provided for @todoMarkPending.
  ///
  /// In en, this message translates to:
  /// **'Mark as pending'**
  String get todoMarkPending;

  /// No description provided for @todoActions.
  ///
  /// In en, this message translates to:
  /// **'Todo actions'**
  String get todoActions;

  /// No description provided for @todoSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search todos...'**
  String get todoSearchHint;

  /// No description provided for @todoAllTasks.
  ///
  /// In en, this message translates to:
  /// **'All tasks'**
  String get todoAllTasks;

  /// No description provided for @todoAllUsers.
  ///
  /// In en, this message translates to:
  /// **'All users'**
  String get todoAllUsers;

  /// No description provided for @todoFilterUser.
  ///
  /// In en, this message translates to:
  /// **'Filter by user'**
  String get todoFilterUser;

  /// No description provided for @todoClearUserFilter.
  ///
  /// In en, this message translates to:
  /// **'Clear user filter'**
  String get todoClearUserFilter;

  /// No description provided for @todoClearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get todoClearFilters;

  /// No description provided for @todoResults.
  ///
  /// In en, this message translates to:
  /// **'Results'**
  String get todoResults;

  /// No description provided for @todoAdd.
  ///
  /// In en, this message translates to:
  /// **'Add task'**
  String get todoAdd;

  /// No description provided for @todoSelectUser.
  ///
  /// In en, this message translates to:
  /// **'Select user'**
  String get todoSelectUser;

  /// No description provided for @todoConfirmDelete.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this task?'**
  String get todoConfirmDelete;

  /// No description provided for @todoDeleted.
  ///
  /// In en, this message translates to:
  /// **'Task deleted successfully'**
  String get todoDeleted;

  /// No description provided for @todoMarkedCompleted.
  ///
  /// In en, this message translates to:
  /// **'Task marked as completed'**
  String get todoMarkedCompleted;

  /// No description provided for @todoMarkedPending.
  ///
  /// In en, this message translates to:
  /// **'Task marked as pending'**
  String get todoMarkedPending;

  /// No description provided for @todoSaved.
  ///
  /// In en, this message translates to:
  /// **'Task saved successfully'**
  String get todoSaved;

  /// No description provided for @todoPartialData.
  ///
  /// In en, this message translates to:
  /// **'Unable to load tasks from the server. Only locally saved tasks are displayed.'**
  String get todoPartialData;

  /// No description provided for @todoAvailableStats.
  ///
  /// In en, this message translates to:
  /// **'Available tasks summary'**
  String get todoAvailableStats;

  /// No description provided for @todoNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No tasks match the selected filters'**
  String get todoNoMatches;

  /// No description provided for @todoNoLocalTasks.
  ///
  /// In en, this message translates to:
  /// **'No locally saved tasks'**
  String get todoNoLocalTasks;

  /// No description provided for @todoEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit task'**
  String get todoEdit;

  /// No description provided for @todoTitle.
  ///
  /// In en, this message translates to:
  /// **'Task description'**
  String get todoTitle;

  /// No description provided for @todoTitleHint.
  ///
  /// In en, this message translates to:
  /// **'Enter the task description'**
  String get todoTitleHint;

  /// No description provided for @todoTitleRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter the task description'**
  String get todoTitleRequired;

  /// No description provided for @todoUserRequired.
  ///
  /// In en, this message translates to:
  /// **'Please select a user'**
  String get todoUserRequired;

  /// No description provided for @todoStatus.
  ///
  /// In en, this message translates to:
  /// **'Task status'**
  String get todoStatus;

  /// No description provided for @todoSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving task...'**
  String get todoSaving;

  /// No description provided for @todoDiscardTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard changes'**
  String get todoDiscardTitle;

  /// No description provided for @todoDiscardMessage.
  ///
  /// In en, this message translates to:
  /// **'You have unsaved changes. Do you want to discard them?'**
  String get todoDiscardMessage;

  /// No description provided for @todoDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard changes'**
  String get todoDiscard;

  /// No description provided for @settingsLanguage.
  ///
  /// In en, this message translates to:
  /// **'App language'**
  String get settingsLanguage;

  /// No description provided for @settingsTheme.
  ///
  /// In en, this message translates to:
  /// **'App appearance'**
  String get settingsTheme;

  /// No description provided for @settingsThemeSystem.
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get settingsThemeSystem;

  /// No description provided for @settingsThemeLight.
  ///
  /// In en, this message translates to:
  /// **'Light mode'**
  String get settingsThemeLight;

  /// No description provided for @settingsThemeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark mode'**
  String get settingsThemeDark;

  /// No description provided for @settingsTextSize.
  ///
  /// In en, this message translates to:
  /// **'Text size'**
  String get settingsTextSize;

  /// No description provided for @settingsTextSizeSmall.
  ///
  /// In en, this message translates to:
  /// **'Small'**
  String get settingsTextSizeSmall;

  /// No description provided for @settingsTextSizeNormal.
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get settingsTextSizeNormal;

  /// No description provided for @settingsTextSizeLarge.
  ///
  /// In en, this message translates to:
  /// **'Large'**
  String get settingsTextSizeLarge;

  /// No description provided for @settingsTextSizeExtraLarge.
  ///
  /// In en, this message translates to:
  /// **'Extra large'**
  String get settingsTextSizeExtraLarge;

  /// No description provided for @settingsTextPreview.
  ///
  /// In en, this message translates to:
  /// **'This is an example of the application\'s text size.'**
  String get settingsTextPreview;

  /// No description provided for @settingsSaved.
  ///
  /// In en, this message translates to:
  /// **'Settings saved successfully'**
  String get settingsSaved;

  /// No description provided for @settingsSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to save settings'**
  String get settingsSaveFailed;

  /// No description provided for @settingsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to load saved settings'**
  String get settingsLoadFailed;

  /// No description provided for @settingsAbout.
  ///
  /// In en, this message translates to:
  /// **'About application'**
  String get settingsAbout;

  /// No description provided for @aboutVersion.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get aboutVersion;

  /// No description provided for @aboutDescription.
  ///
  /// In en, this message translates to:
  /// **'An application for managing products, users, favorites, carts, invoices and tasks, with Arabic and English language support.'**
  String get aboutDescription;

  /// No description provided for @aboutTechnologies.
  ///
  /// In en, this message translates to:
  /// **'Technologies used'**
  String get aboutTechnologies;

  /// No description provided for @aboutFramework.
  ///
  /// In en, this message translates to:
  /// **'Framework'**
  String get aboutFramework;

  /// No description provided for @aboutStateManagement.
  ///
  /// In en, this message translates to:
  /// **'State management'**
  String get aboutStateManagement;

  /// No description provided for @aboutNetworking.
  ///
  /// In en, this message translates to:
  /// **'Networking'**
  String get aboutNetworking;

  /// No description provided for @aboutLocalDatabase.
  ///
  /// In en, this message translates to:
  /// **'Local database'**
  String get aboutLocalDatabase;

  /// No description provided for @aboutPreferences.
  ///
  /// In en, this message translates to:
  /// **'Preferences'**
  String get aboutPreferences;

  /// No description provided for @aboutSecureStorage.
  ///
  /// In en, this message translates to:
  /// **'Secure storage'**
  String get aboutSecureStorage;

  /// No description provided for @aboutDataSource.
  ///
  /// In en, this message translates to:
  /// **'Data source'**
  String get aboutDataSource;

  /// No description provided for @aboutDataNotice.
  ///
  /// In en, this message translates to:
  /// **'The application uses sample data from DummyJSON and stores changes locally.'**
  String get aboutDataNotice;

  /// No description provided for @aboutLicenses.
  ///
  /// In en, this message translates to:
  /// **'Open-source licenses'**
  String get aboutLicenses;

  /// No description provided for @dashboardStaleData.
  ///
  /// In en, this message translates to:
  /// **'Previous data'**
  String get dashboardStaleData;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
