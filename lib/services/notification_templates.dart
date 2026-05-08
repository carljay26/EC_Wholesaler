class NotificationTemplates {
  NotificationTemplates._();

  static const String appName = 'EC Wholesale';

  static const String testTitle = 'EC Wholesale';
  static const String testBody = 'Test notification sent successfully.';

  static const String welcomeBackTitle = 'Welcome Back';
  static const String welcomeBackBody =
      'Welcome back! Your store dashboard is ready.';

  static const String resetLinkSentTitle = 'Reset Link Sent';
  static const String resetLinkSentBody =
      'The reset link has been sent to your email.';

  static const String newOrderTitle = 'New Order Received';
  static const String newOrderBody = 'A new customer order has been confirmed.';

  static const String paymentConfirmedTitle = 'Payment Confirmed';
  static const String paymentConfirmedBody =
      'Order has been paid successfully.';

  static const String lowStockTitle = 'Low Stock Alert';
  static const String lowStockBody =
      'Some products are running low. Please restock soon.';

  static const String outOfStockTitle = 'Out of Stock';
  static const String outOfStockBody =
      'One or more products are now out of stock.';

  static const String printerDisconnectedTitle = 'Printer Disconnected';
  static const String printerDisconnectedBody =
      'Thermal printer is not connected. Please reconnect.';

  static const String printerReadyTitle = 'Printer Ready';
  static const String printerReadyBody =
      'Printer is connected and ready to use.';

  static const String barberTimedInTitle = 'Barber Timed In';
  static const String barberTimedOutTitle = 'Barber Timed Out';
  static const String cashAdvanceAddedTitle = 'Cash Advance Added';
  static const String dailySummaryTitle = 'Daily Summary';
  static const String dailySummaryBody =
      "Today's sales and barbershop overview are ready.";
  static const String dailySummaryReadyTitle = 'Daily Summary Ready';
  static const String dailySummaryReadyBody =
      "Today's sales, profit, and top products are ready to review.";
  static const String barbershopSummaryTitle = 'Barbershop Summary';
  static const String barbershopSummaryBody =
      "Today's total cuts, shares, and owner profit are now available.";

  static String barberTimedInBody(String barberName) =>
      '$barberName has timed in.';
  static String barberTimedOutBody(String barberName) =>
      '$barberName has timed out.';
  static String cashAdvanceAddedBody(String barberName) =>
      'A new cash advance entry was added for $barberName.';
}
