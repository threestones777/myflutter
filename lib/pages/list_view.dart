import 'package:intaroado/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class Lists extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      children: <Widget>[
        //Flex的两个子widget按1：2来占据水平空间
        Table(
          border: TableBorder.all(), // 添加边框
          children: [
            TableRow(
              children: [
                TableCell(
                    child: Text(l10n.peopleName, textAlign: TextAlign.center)),
                TableCell(
                    child: Text(l10n.peopleAge, textAlign: TextAlign.center)),
                TableCell(
                    child: Text(l10n.peopleOccupation,
                        textAlign: TextAlign.center)),
              ],
            ),
            TableRow(
              children: [
                TableCell(child: Text('张三')),
                TableCell(child: Text('28')),
                TableCell(child: Text(l10n.peopleEngineer)),
              ],
            ),
            TableRow(
              children: [
                TableCell(child: Text('李四')),
                TableCell(child: Text('32')),
                TableCell(child: Text(l10n.peopleDesigner)),
              ],
            ),
          ],
        ),
        DataTable(
          columns: [
            DataColumn(label: Text(l10n.peopleName)),
            DataColumn(label: Text(l10n.peopleAge)),
            DataColumn(label: Text(l10n.peopleOccupation)),
          ],
          rows: [
            DataRow(cells: [
              DataCell(Text('张三')),
              DataCell(Text('28')),
              DataCell(Text(l10n.peopleEngineer)),
            ]),
            DataRow(cells: [
              DataCell(Text('李四')),
              DataCell(Text('32')),
              DataCell(Text(l10n.peopleDesigner)),
            ]),
          ],
        ),
        Column(
          children: [
            // 表头
            Container(
              color: Colors.grey[200],
              child: Row(
                children: [
                  Expanded(
                      flex: 2,
                      child: Text(l10n.peopleName, textAlign: TextAlign.left)),
                  Expanded(
                      child: Text(l10n.peopleAge, textAlign: TextAlign.left)),
                  Expanded(
                      flex: 4,
                      child: Text(l10n.peopleOccupation,
                          textAlign: TextAlign.left)),
                ],
              ),
            ),
            // 表格内容
            ListView.builder(
              shrinkWrap: true,
              itemCount: 3,
              itemBuilder: (context, index) {
                return Container(
                  decoration: BoxDecoration(
                    border:
                        Border(bottom: BorderSide(color: Colors.grey[300]!)),
                  ),
                  child: Row(
                    children: [
                      Expanded(flex: 2, child: Text(index == 0 ? '张三' : '李四')),
                      Expanded(child: Text(index == 0 ? '28' : '32')),
                      Expanded(
                          flex: 4,
                          child: Text(index == 0
                              ? l10n.peopleEngineer
                              : l10n.peopleDesigner)),
                    ],
                  ),
                );
              },
            ),
          ],
        )
      ],
    );
  }
}
