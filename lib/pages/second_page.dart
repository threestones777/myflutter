import 'package:intaroado/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dio/dio.dart';

final dio = Dio();

class SecondPage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Color(0xFF1c3c31),
        leading: Builder(builder: (context) {
          return IconButton(
            icon: Icon(Icons.reply_all, color: Colors.white), //自定义图标
            onPressed: () {
              Navigator.pop(context); //返回
            },
          );
        }),
        title: Text(
          l10n.settings,
          style: TextStyle(color: Colors.white),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              Container(
                width: double.infinity, // 宽度100%
                height: 300,
                decoration: BoxDecoration(
                  image: DecorationImage(
                    image: AssetImage('assets/vip.jpeg'), // 本地图片
                    fit: BoxFit.cover, // 图片填充方式
                  ),
                ),
                child: Center(
                    child: Text('王振磊',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white, fontSize: 36))),
              ),
              Container(
                color: Colors.white,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      height: 30,
                    ),
                    Padding(
                      padding: EdgeInsets.only(left: 15, top: 10),
                      child: Text(l10n.secondCommon, style: TextStyle(fontSize: 18)),
                    ),
                    SizedBox(
                      height: 30,
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: <Widget>[
                        _buildFuncItem(Icons.hearing, l10n.secondFollowing),
                        _buildFuncItem(Icons.notifications_none, l10n.secondNotifications),
                        _buildFuncItem(Icons.star_border, l10n.secondFavorites),
                        _buildFuncItem(Icons.history, l10n.secondHistory),
                      ],
                    ),
                    SizedBox(
                      height: 30,
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: <Widget>[
                        _buildFuncItem(Icons.hearing, l10n.secondFollowing),
                        _buildFuncItem(Icons.notifications_none, l10n.secondNotifications),
                        _buildFuncItem(Icons.star_border, l10n.secondFavorites),
                        _buildFuncItem(Icons.history, l10n.secondHistory),
                      ],
                    ),
                    SizedBox(
                      height: 30,
                    ),
                    Padding(
                      padding: EdgeInsets.only(left: 15, top: 10),
                      child: Text(
                        l10n.secondMore,
                        style: TextStyle(fontSize: 18),
                      ),
                    ),
                    SizedBox(
                      height: 30,
                    ),
                    Table(
                      children: <TableRow>[
                        TableRow(children: <Widget>[
                          _buildFuncItem(Icons.memory, l10n.secondMembership),
                          _buildFuncItem(Icons.public, l10n.secondCharity),
                          _buildFuncItem(Icons.merge_type, l10n.secondNightMode),
                          _buildFuncItem(Icons.comment, l10n.secondComments),
                        ]),
                        TableRow(children: <Widget>[
                          Container(
                            height: 30,
                          ),
                          Container(),
                          Container(),
                          Container(),
                        ]),
                        TableRow(children: <Widget>[
                          _buildFuncItem(Icons.favorite_border, l10n.secondLikes),
                          _buildFuncItem(Icons.scanner, l10n.secondScan),
                          _buildFuncItem(Icons.fingerprint, l10n.secondAds),
                          _buildFuncItem(Icons.fingerprint, l10n.secondAds),
                        ]),
                        TableRow(children: <Widget>[
                          Container(
                            height: 30,
                          ),
                          Container(),
                          Container(),
                          Container(),
                        ]),
                        TableRow(children: <Widget>[
                          _buildFuncItem(Icons.favorite_border, l10n.secondLikes),
                          _buildFuncItem(Icons.scanner, l10n.secondScan),
                          _buildFuncItem(Icons.fingerprint, l10n.secondAds),
                          _buildFuncItem(Icons.fingerprint, l10n.secondAds),
                        ]),
                      ],
                    ),
                    SizedBox(
                      height: 300,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Widget _buildFuncItem(IconData iconData, String txt) {
  return Column(
    children: <Widget>[
      Icon(iconData, size: 30),
      Text(txt),
    ],
  );
}
