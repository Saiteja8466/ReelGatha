import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';
import 'package:reelgatha/core/network/live_app_state.dart';
import 'package:reelgatha/data/models/backend_models.dart';

/// Server-verified Razorpay INR order creation, disclosure & verification sheet.
Future<bool> showRazorpayCheckoutSheet(
  BuildContext context, {
  required LiveReelGathaAppState appState,
  required String productType,
  String? seriesId,
  String? planCode,
  String? titleOverride,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.charcoalCard,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => _RazorpayCheckoutSheetBody(
      appState: appState,
      productType: productType,
      seriesId: seriesId,
      planCode: planCode,
      titleOverride: titleOverride,
    ),
  );
  return result == true;
}

class _RazorpayCheckoutSheetBody extends StatefulWidget {
  const _RazorpayCheckoutSheetBody({
    required this.appState,
    required this.productType,
    this.seriesId,
    this.planCode,
    this.titleOverride,
  });

  final LiveReelGathaAppState appState;
  final String productType;
  final String? seriesId;
  final String? planCode;
  final String? titleOverride;

  @override
  State<_RazorpayCheckoutSheetBody> createState() =>
      _RazorpayCheckoutSheetBodyState();
}

class _RazorpayCheckoutSheetBodyState
    extends State<_RazorpayCheckoutSheetBody> {
  RazorpayOrderModel? _order;
  bool _loadingOrder = true;
  bool _submitting = false;
  String? _error;

  final _paymentIdController = TextEditingController();
  final _signatureController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _initOrder();
  }

  @override
  void dispose() {
    _paymentIdController.dispose();
    _signatureController.dispose();
    super.dispose();
  }

  Future<void> _initOrder() async {
    setState(() {
      _loadingOrder = true;
      _error = null;
    });
    try {
      final created = await widget.appState.createRazorpayOrder(
        productType: widget.productType,
        seriesId: widget.seriesId,
        planCode: widget.planCode,
      );
      if (!mounted) return;
      setState(() {
        _order = created;
        _loadingOrder = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loadingOrder = false;
      });
    }
  }

  Future<void> _completeSandbox() async {
    if (_order == null) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.appState.completeSandboxRazorpayAndSync(_order!.orderId);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _submitting = false;
      });
    }
  }

  Future<void> _verifyLiveProof() async {
    if (_order == null) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.appState.verifyRazorpayAndSync(
        orderId: _order!.orderId,
        paymentId: _paymentIdController.text.trim(),
        signature: _signatureController.text.trim(),
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          20 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: AppColors.borderSubtle,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      widget.titleOverride ?? 'Razorpay Secure Checkout',
                      style: Theme.of(context).textTheme.titleLarge,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (_loadingOrder)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error != null && _order == null)
                Column(
                  children: [
                    Text(
                      _error!,
                      style: const TextStyle(color: AppColors.error),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: _initOrder,
                      child: const Text('Retry Order'),
                    ),
                  ],
                )
              else if (_order != null) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.obsidian,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.goldBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _order!.productName,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${_order!.displayPrice} INR • Order ${_order!.orderId}',
                        style: const TextStyle(
                          color: AppColors.goldBright,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _order!.description,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (_error != null) ...[
                  Text(
                    _error!,
                    style: const TextStyle(color: AppColors.error, fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                ],
                if (_order!.razorpayMode == 'sandbox_local') ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.goldSurface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.goldBorder),
                    ),
                    child: const Text(
                      'Sandbox Test Mode: Verifies HMAC-SHA256 payment signature on the backend without charging real money. Set RAZORPAY_MODE=razorpay_test on backend for hosted Razorpay keys.',
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    onPressed: _submitting ? null : _completeSandbox,
                    icon: const Icon(Icons.verified_outlined),
                    label: Text(
                      _submitting
                          ? 'Verifying Signature...'
                          : 'Complete Test Payment (${_order!.displayPrice})',
                    ),
                  ),
                ] else ...[
                  Text(
                    'Razorpay ${_order!.razorpayMode} active (Key: ${_order!.keyId}). Enter verified Razorpay callback proof after checkout:',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _paymentIdController,
                    decoration: const InputDecoration(
                      labelText: 'razorpay_payment_id',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _signatureController,
                    decoration: const InputDecoration(
                      labelText: 'razorpay_signature (HMAC-SHA256)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton(
                    onPressed: _submitting ? null : _verifyLiveProof,
                    child: Text(
                      _submitting ? 'Verifying...' : 'Verify Razorpay Signature',
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}
