import 'db.dart';
import 'store.dart';
import 'util.dart';

class ReportTable {
  final String title;
  final List<String> headers;
  final List<List<String>> rows;
  final List<String> notes;
  ReportTable(this.title, this.headers, this.rows, {this.notes = const []});
}

class DateRange {
  final DateTime from, to; // inclusive
  const DateRange(this.from, this.to);
  bool has(String? s) {
    final d = parseDate(s);
    return d != null && !d.isBefore(from) && !d.isAfter(to);
  }

  String get label => '${fmtDate(dateStr(from))} to ${fmtDate(dateStr(to))}';
}

String _n(num v) => v % 1 == 0 ? '${v.toInt()}' : v.toStringAsFixed(1);
String d(Rec x, String k) => x.s(k).isEmpty ? '' : fmtDate(x.s(k));

/// The reports of the requirements document. Every figure is calculated from the recorded data, not typed in.
const reportNames = ['Items', 'Overdue items', 'Stock movements', 'Customers and loyalty', 'Loyalty points', 'Sales and billing', 'Sales and billing by status', 'Sales and billing by mode', 'Overdue sales and billing', 'Suppliers', 'Purchases and payables', 'Purchases and payables by status', 'Purchases and payables by supplier', 'Overdue purchases and payables', 'Day closing', 'Overdue day closing'];

Future<ReportTable> buildReport(String name, DateRange r) async {
  switch (name) {
    case 'Items':
      final rows = [for (final x in await Store.sorted(tItem)) if (r.has(x.s('expiry'))) [x.s('name'), x.s('code'), x.s('category'), x.s('unit'), x.s('price'), x.s('taxPct')]];
      return ReportTable(name, ['Name', 'Code', 'Category', 'Unit', 'Price', 'Tax %'], rows, notes: []);
    case 'Overdue items':
      final rows = [for (final x in await Store.sorted(tItem)) if (r.has(x.s('expiry')) && (itemAlert(x) == 3)) [x.s('name'), x.s('code'), x.s('category'), x.s('unit'), x.s('price'), x.s('taxPct')]];
      return ReportTable(name, ['Name', 'Code', 'Category', 'Unit', 'Price', 'Tax %'], rows, notes: ['Records whose date has passed and which are not finished.']);
    case 'Stock movements':
      final rows = [for (final x in await Store.sorted(tMove)) if (r.has(x.s('moveDate'))) [x.s('itemName'), d(x, 'moveDate'), x.s('kind'), x.s('qty'), x.s('batch'), x.s('note')]];
      return ReportTable(name, ['Item', 'Move date', 'Kind', 'Qty', 'Batch', 'Note'], rows, notes: []);
    case 'Customers and loyalty':
      final rows = [for (final x in await Store.sorted(tCustomer)) if (true) [x.s('name'), x.s('mobile'), x.s('points')]];
      return ReportTable(name, ['Name', 'Mobile', 'Points'], rows, notes: []);
    case 'Loyalty points':
      final rows = [for (final x in await Store.sorted(tLoyal)) if (r.has(x.s('entryDate'))) [x.s('customerName'), d(x, 'entryDate'), x.s('kind'), x.s('points'), x.s('note')]];
      return ReportTable(name, ['Customer', 'Entry date', 'Kind', 'Points', 'Note'], rows, notes: []);
    case 'Sales and billing':
      final rows = [for (final x in await Store.sorted(tSale)) if (r.has(x.s('saleDate'))) [x.s('no'), d(x, 'saleDate'), x.s('customerName'), x.s('amount'), x.s('discount'), x.s('taxPct'), x.s('total')]];
      return ReportTable(name, ['No', 'Sale date', 'Customer', 'Amount', 'Discount', 'Tax %', 'Total'], rows, notes: []);
    case 'Sales and billing by status':
      final rs = [for (final x in await Store.list(tSale)) if (r.has(x.s('saleDate'))) x];
      final by = <String, int>{};
      for (final x in rs) {
        final k = x.s('status').isEmpty ? '(none)' : x.s('status');
        by[k] = (by[k] ?? 0) + 1;
      }
      final rows = [for (final e in by.entries) [e.key, '${e.value}']];
      rows.sort((a, b) => a[0].compareTo(b[0]));
      return ReportTable(name, ['Status', 'Count'], rows, notes: [r.label]);
    case 'Sales and billing by mode':
      final rs = [for (final x in await Store.list(tSale)) if (r.has(x.s('saleDate'))) x];
      final by = <String, List<Rec>>{};
      for (final x in rs) {
        by.putIfAbsent(x.s('mode').isEmpty ? '(none)' : x.s('mode'), () => []).add(x);
      }
      final rows = [for (final e in by.entries) [e.key, '${e.value.length}', _n(e.value.fold<double>(0, (a, x) => a + (double.tryParse(x.s('total')) ?? 0)))]];
      rows.sort((a, b) => a[0].compareTo(b[0]));
      return ReportTable(name, ['Mode', 'Count', 'Total'], rows, notes: [r.label]);
    case 'Overdue sales and billing':
      final rows = [for (final x in await Store.sorted(tSale)) if (r.has(x.s('saleDate')) && (saleAlert(x) == 3)) [x.s('no'), d(x, 'saleDate'), x.s('customerName'), x.s('amount'), x.s('discount'), x.s('taxPct'), x.s('total')]];
      return ReportTable(name, ['No', 'Sale date', 'Customer', 'Amount', 'Discount', 'Tax %', 'Total'], rows, notes: ['Records whose date has passed and which are not finished.']);
    case 'Suppliers':
      final rows = [for (final x in await Store.sorted(tSupplier)) if (true) [x.s('name'), x.s('mobile'), x.s('address'), x.s('gstin')]];
      return ReportTable(name, ['Name', 'Mobile', 'Address', 'GSTIN'], rows, notes: []);
    case 'Purchases and payables':
      final rows = [for (final x in await Store.sorted(tPurchase)) if (r.has(x.s('purDate'))) [x.s('no'), x.s('supplierName'), d(x, 'purDate'), x.s('invoiceNo'), x.s('amount'), x.s('paid'), x.s('balance')]];
      return ReportTable(name, ['No', 'Supplier', 'Pur date', 'Invoice no', 'Amount', 'Paid', 'Balance'], rows, notes: []);
    case 'Purchases and payables by status':
      final rs = [for (final x in await Store.list(tPurchase)) if (r.has(x.s('purDate'))) x];
      final by = <String, int>{};
      for (final x in rs) {
        final k = x.s('status').isEmpty ? '(none)' : x.s('status');
        by[k] = (by[k] ?? 0) + 1;
      }
      final rows = [for (final e in by.entries) [e.key, '${e.value}']];
      rows.sort((a, b) => a[0].compareTo(b[0]));
      return ReportTable(name, ['Status', 'Count'], rows, notes: [r.label]);
    case 'Purchases and payables by supplier':
      final rs = [for (final x in await Store.list(tPurchase)) if (r.has(x.s('purDate'))) x];
      final by = <String, List<Rec>>{};
      for (final x in rs) {
        by.putIfAbsent(x.s('supplierName').isEmpty ? '(none)' : x.s('supplierName'), () => []).add(x);
      }
      final rows = [for (final e in by.entries) [e.key, '${e.value.length}', _n(e.value.fold<double>(0, (a, x) => a + (double.tryParse(x.s('amount')) ?? 0)))]];
      rows.sort((a, b) => a[0].compareTo(b[0]));
      return ReportTable(name, ['Supplier', 'Count', 'Amount'], rows, notes: [r.label]);
    case 'Overdue purchases and payables':
      final rows = [for (final x in await Store.sorted(tPurchase)) if (r.has(x.s('purDate')) && (purchaseAlert(x) == 3)) [x.s('no'), x.s('supplierName'), d(x, 'purDate'), x.s('invoiceNo'), x.s('amount'), x.s('paid'), x.s('balance')]];
      return ReportTable(name, ['No', 'Supplier', 'Pur date', 'Invoice no', 'Amount', 'Paid', 'Balance'], rows, notes: ['Records whose date has passed and which are not finished.']);
    case 'Day closing':
      final rows = [for (final x in await Store.sorted(tClosing)) if (r.has(x.s('closeDate'))) [d(x, 'closeDate'), x.s('opening'), x.s('sales'), x.s('expenses'), x.s('expected'), x.s('counted')]];
      return ReportTable(name, ['Close date', 'Opening', 'Sales', 'Expenses', 'Expected', 'Counted'], rows, notes: []);
    case 'Overdue day closing':
      final rows = [for (final x in await Store.sorted(tClosing)) if (r.has(x.s('closeDate')) && (closingAlert(x) == 3)) [d(x, 'closeDate'), x.s('opening'), x.s('sales'), x.s('expenses'), x.s('expected'), x.s('counted')]];
      return ReportTable(name, ['Close date', 'Opening', 'Sales', 'Expenses', 'Expected', 'Counted'], rows, notes: ['Records whose date has passed and which are not finished.']);
  }
  return ReportTable(name, ['Report'], const [], notes: ['Unknown report']);
}
