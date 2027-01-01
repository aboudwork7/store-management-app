import 'package:store/core/errors/exceptions.dart';

import 'package:store/features/products/data/repositories/products_repository.dart';
import 'package:store/features/users/data/repositories/users_repository.dart';
import 'package:store/features/carts/data/repositories/carts_repository.dart';
import 'package:store/features/todos/data/repositories/todos_repository.dart';

import '../models/dashboard_summary_model.dart';

class DashboardRepository {
  final ProductsRepository productsRepository;
  final UsersRepository usersRepository;
  final CartsRepository cartsRepository;
  final TodosRepository todosRepository;

  static const int lowStockThreshold = 10;

  DashboardRepository({
    required this.productsRepository,
    required this.usersRepository,
    required this.cartsRepository,
    required this.todosRepository,
  }) {
    final accountId = productsRepository.accountId;

    if (accountId <= 0 ||
        usersRepository.accountId != accountId ||
        cartsRepository.accountId != accountId ||
        todosRepository.accountId != accountId) {
      throw ArgumentError(
        'Invalid dashboard repository account',
      );
    }
  }

  // Products statistics.

  Future<DashboardSummaryModel>
      getProductsSummary() async {
    final page =
        await productsRepository.fetchProducts(
      limit: 0,
      skip: 0,
    );

    final products = page.products;

    if (products.length != page.total) {
      throw const ApiException(
        type: ApiErrorType.unknown,
      );
    }

    final lowStockProducts = <LowStockProduct>[];

    final categories = <String, int>{};

    for (final product in products) {
      final category = product.category;

      categories[category] =
          (categories[category] ?? 0) + 1;

      if (product.stock <= lowStockThreshold) {
        lowStockProducts.add(
          LowStockProduct(
            id: product.remoteId,
            recordKey: product.recordKey,
            title: product.title,
            stock: product.stock,
            thumbnail: product.thumbnail,
          ),
        );
      }
    }

    lowStockProducts.sort((a, b) {
      final result = a.stock.compareTo(b.stock);

      if (result != 0) {
        return result;
      }

      return a.title.compareTo(b.title);
    });

    return DashboardSummaryModel(
      totalProducts: products.length,

      lowStockProducts:
          List<LowStockProduct>.unmodifiable(
        lowStockProducts,
      ),

      categoryDistribution:
          Map<String, int>.unmodifiable(
        categories,
      ),
    );
  }

  // Users statistics.

  Future<int> getUsersCount() async {
    final page = await usersRepository.fetchUsers(
      limit: 1,
      skip: 0,
    );

    return page.total;
  }

  // Carts statistics.

  Future<int> getCartsCount() async {
    final remotePage =
        await cartsRepository.fetchRemoteCarts(
      limit: 1,
      skip: 0,
    );

    final localCarts =
        await cartsRepository.getDrafts();

    return remotePage.total + localCarts.length;
  }

  // Tasks statistics.

  Future<DashboardSummaryModel>
      getTasksSummary() async {
    final result =
        await todosRepository.fetchTodos();

    // Do not display incomplete statistics
    // as complete dashboard totals.

    final remoteError = result.remoteError;

    if (remoteError != null) {
      throw ApiException(
        type: remoteError,
      );
    }

    int completedTasks = 0;
    int pendingTasks = 0;

    for (final todo in result.items) {
      if (todo.completed) {
        completedTasks++;
      } else {
        pendingTasks++;
      }
    }

    return DashboardSummaryModel(
      completedTasks: completedTasks,
      pendingTasks: pendingTasks,
    );
  }
}