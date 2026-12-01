// GFAppBar in GetWidget 7 looks up the Flutter SDK's ScaffoldState.
import 'package:flutter/material.dart' as legacy show Scaffold; // ignore: deprecated_member_use
import 'package:intaroado/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:getwidget/getwidget.dart';

class GetWidgetPage extends StatefulWidget {
  const GetWidgetPage({super.key});

  @override
  State<GetWidgetPage> createState() => _GetWidgetPageState();
}

class _GetWidgetPageState extends State<GetWidgetPage> {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return legacy.Scaffold(
      appBar: GFAppBar(
        leading: GFIconButton(
          icon: Icon(
            Icons.reply_all,
            color: Colors.white,
          ),
          onPressed: () {
            Navigator.pop(context);
          },
          type: GFButtonType.transparent,
        ),
        // searchBar: true,
        title: Text(l10n.getWidgetAppBar),
        actions: <Widget>[
          GFIconButton(
            icon: Icon(
              Icons.favorite,
              color: Colors.white,
            ),
            onPressed: () {},
            type: GFButtonType.transparent,
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Container(
            color: Color(0xFFffffff),
            // 使用 MediaQuery 获取屏幕高度
            height: MediaQuery.of(context).size.height,
            child: Column(
              children: [
                GFButton(
                  onPressed: () {},
                  text: l10n.getWidgetPrimary,
                  shape: GFButtonShape.pills,
                ),
                GFListTile(
                    color: Colors.grey,
                    titleText: l10n.getWidgetTitle,
                    subTitleText: l10n.getWidgetSubtitle,
                    icon: Icon(Icons.favorite)),
                GestureDetector(
                    onTap: () => GFToast.showToast(
                        l10n.getWidgetToastMessage,
                        context,
                        toastPosition: GFToastPosition.TOP,
                        textStyle:
                            TextStyle(fontSize: 16, color: GFColors.DARK),
                        backgroundColor: GFColors.LIGHT,
                        trailing: Icon(
                          Icons.notifications,
                          color: GFColors.SUCCESS,
                        )),
                    child: Container(
                      margin:
                          const EdgeInsets.only(left: 15, right: 15, top: 20),
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                          borderRadius:
                              const BorderRadius.all(Radius.circular(7)),
                          color: GFColors.DARK,
                          boxShadow: [
                            BoxShadow(
                                color: Colors.black.withValues(alpha: 0.40),
                                blurRadius: 5)
                          ]),
                      child: GFListTile(
                          color: Colors.pinkAccent,
                          title: Text(
                            l10n.getWidgetShowToast,
                            style: const TextStyle(color: GFColors.WHITE),
                          ),
                          icon: Icon(
                            Icons.forward,
                            color: GFColors.SUCCESS,
                          )),
                    )),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
