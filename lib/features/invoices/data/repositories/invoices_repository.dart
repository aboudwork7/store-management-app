import 'package:dio/dio.dart';

import 'package:store/core/errors/exceptions.dart';

import 'package:store/features/carts/data/repositories/carts_repository.dart';

import 'package:store/features/users/data/models/address_model.dart';
import 'package:store/features/users/data/models/user_model.dart';

import '../../domain/invoice_generator.dart';

import '../dao/invoice_dao.dart';
import '../models/invoice_model.dart';

class InvoicesRepository {
  final InvoiceDao _invoiceDao;

  final CartsRepository _cartsRepository;

  final int accountId;

  InvoicesRepository(
    this._invoiceDao,
    this._cartsRepository, {
    required this.accountId,
  }) {
    if (accountId <= 0 ||
        _cartsRepository.accountId != accountId) {
      throw ArgumentError(
        'Invalid account configuration',
      );
    }
  }

  // Get invoices

  Future<List<InvoiceModel>> getInvoices({
    InvoiceStatus? status,

    String query = '',

    DateTime? fromInclusive,

    DateTime? toExclusive,
  }) {
    return _invoiceDao.getAll(
      accountId: accountId,

      status: status,

      query: query,

      fromInclusive: fromInclusive,

      toExclusive: toExclusive,
    );
  }

  // Get invoice details

  Future<InvoiceModel> getInvoiceById(
    int invoiceId,
  ) async {
    final invoice = await _invoiceDao.getById(
      accountId: accountId,

      invoiceId: invoiceId,
    );

    if (invoice == null) {
      throw const InvoiceDaoException(
        InvoiceDaoError.invoiceNotFound,
      );
    }

    return invoice;
  }

  // Find invoice by source cart

  Future<InvoiceModel?> getInvoiceByCartId(
    int cartId,
  ) {
    return _invoiceDao.getBySourceCartId(
      accountId: accountId,

      sourceCartId: cartId,
    );
  }

  // Create invoice from saved cart

  Future<InvoiceModel> createInvoiceFromCart(
    int cartId, {
    CancelToken? cancelToken,
  }) async {
    _checkCancellation(cancelToken);

    if (cartId <= 0) {
      throw const InvoiceDaoException(
        InvoiceDaoError.invalidCart,
      );
    }

    // Prevent duplicate invoice

    final existingInvoice =
        await getInvoiceByCartId(cartId);

    if (existingInvoice != null) {
      throw const InvoiceDaoException(
        InvoiceDaoError.alreadyInvoiced,
      );
    }

    _checkCancellation(cancelToken);

    // Load saved cart

    final draft =
        await _cartsRepository.getDraftById(cartId);

    if (draft.accountId != accountId) {
      throw const InvoiceDaoException(
        InvoiceDaoError.invalidAccount,
      );
    }

    if (draft.isInvoiced) {
      throw const InvoiceDaoException(
        InvoiceDaoError.alreadyInvoiced,
      );
    }

    // Initial validation

    final initialIssues =
        _cartsRepository.validateForInvoice(
      draft,
    );

    if (initialIssues.isNotEmpty) {
      throw InvoiceGenerationException(
        InvoiceGenerationError.invalidCart,

        issues: initialIssues,
      );
    }

    _checkCancellation(cancelToken);

    // Load customer information

    final customer =
        await _cartsRepository.getCustomerByKey(
      draft.customerKey,

      cancelToken: cancelToken,
    );

    if (customer.recordKey != draft.customerKey) {
      throw const ApiException(
        type: ApiErrorType.validation,
      );
    }

    // Build customer snapshot

    final customerSnapshot =
        _buildCustomerSnapshot(customer);

    _checkCancellation(cancelToken);

    // Refresh available stock

    final stock =
        await _cartsRepository.loadAvailableStock(
      draft.items.map(
        (item) => item.productKey,
      ),

      cancelToken: cancelToken,
    );

    _checkCancellation(cancelToken);

    // Validate using updated stock

    final validationIssues =
        _cartsRepository.validateForInvoice(
      draft,

      availableStock: stock,
    );

    if (validationIssues.isNotEmpty) {
      throw InvoiceGenerationException(
        InvoiceGenerationError.invalidCart,

        issues: validationIssues,
      );
    }

    // Ensure all product stock values are verified

    for (final item in draft.items) {
      final availableStock =
          stock[item.productKey];

      if (availableStock == null ||
          availableStock < 0) {
        throw InvoiceGenerationException(
          InvoiceGenerationError.stockNotVerified,
        );
      }
    }

    _checkCancellation(cancelToken);

    // Save invoice and update cart atomically

    return _invoiceDao.createFromCart(
      accountId: accountId,

      expectedDraft: draft,

      availableStock: stock,

      customerSnapshot: customerSnapshot,
    );
  }

  // Customer snapshot

  Map<String, Object?> _buildCustomerSnapshot(
    UserModel customer,
  ) {
    return {
      'customer_key': customer.recordKey,

      'customer_name': customer.fullName,

      'first_name': customer.firstName,

      'last_name': customer.lastName,

      'email': customer.email,

      'phone': customer.phone,

      'address': _buildAddressSnapshot(
        customer.address,
      ),
    };
  }

  // Customer address snapshot

  Map<String, Object?> _buildAddressSnapshot(
    AddressModel? address,
  ) {
    if (address == null) {
      return const {};
    }

    return {
      'street': address.street,
      'city': address.city,
      'state': address.state,
      'postal_code': address.postalCode,
      'country': address.country,
    };
  }

  // Approve invoice

  Future<InvoiceModel> approveInvoice(
    int invoiceId,
  ) {
    return _invoiceDao.approveInvoice(
      accountId: accountId,

      invoiceId: invoiceId,
    );
  }

  // Cancel invoice

  Future<InvoiceModel> cancelInvoice(
    int invoiceId,
  ) {
    return _invoiceDao.cancelInvoice(
      accountId: accountId,

      invoiceId: invoiceId,
    );
  }

  // Change invoice status

  Future<InvoiceModel> changeInvoiceStatus(
    int invoiceId,

    InvoiceStatus status,
  ) {
    return _invoiceDao.changeStatus(
      accountId: accountId,

      invoiceId: invoiceId,

      status: status,
    );
  }

  // Check request cancellation

  void _checkCancellation(
    CancelToken? cancelToken,
  ) {
    if (cancelToken?.isCancelled == true) {
      throw const ApiException(
        type: ApiErrorType.cancelled,
      );
    }
  }
}