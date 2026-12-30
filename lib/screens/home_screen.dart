import 'package:flutter/material.dart';
import 'package:nasa_apod_app/services/day_focus.dart';
import 'package:nasa_apod_app/sky/glass.dart';
import 'package:nasa_apod_app/sky/logbook_page.dart';
import 'package:nasa_apod_app/sky/sky_page.dart';
import 'package:nasa_apod_app/theme/tokens.dart';
import 'package:provider/provider.dart';

/// Two tabs in a floating glass bar: Sky (tonight and the archive on one page)
/// and Logbook.
class HomeScreen extends StatefulWidget {
  static const routeName = '/home';
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final GlobalKey<SkyPageState> _sky = GlobalKey<SkyPageState>();
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Sky.void_,
      body: Stack(
        children: [
          IndexedStack(
            index: _tab,
            children: [
              SkyPage(key: _sky),
              LogbookPage(
                onOpen: (d) {
                  setState(() => _tab = 0);
                  _sky.currentState?.goTo(d);
                },
              ),
            ],
          ),
          Positioned(
            left: Space.l,
            right: Space.l,
            bottom: MediaQuery.of(context).padding.bottom + Space.m,
            child: _TabBar(index: _tab, onTap: (i) => setState(() => _tab = i)),
          ),
        ],
      ),
    );
  }
}

class _TabBar extends StatelessWidget {
  const _TabBar({required this.index, required this.onTap});
  final int index;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final Color accent = context.watch<DayFocus>().accent;
    const List<(String, IconData)> tabs = [('Sky', Icons.auto_awesome), ('Logbook', Icons.bookmarks_outlined)];
    return Glass(
      child: SizedBox(
        height: Sizes.tabBar,
        child: Row(
          children: [
            for (int i = 0; i < tabs.length; i++)
              Expanded(
                child: Semantics(
                  selected: i == index,
                  button: true,
                  label: tabs[i].$1,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(Radii.pill),
                    onTap: () => onTap(i),
                    child: TweenAnimationBuilder<Color?>(
                      tween: ColorTween(end: i == index ? accent : Sky.dim),
                      duration: Motion.accent,
                      builder: (_, c, __) => Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(tabs[i].$2, size: Sizes.iconLg, color: c),
                          const SizedBox(height: Space.tick),
                          Text(
                            tabs[i].$1,
                            style: TextStyle(
                              fontSize: TextSize.tab,
                              fontWeight: i == index ? FontWeight.w600 : FontWeight.w400,
                              color: i == index ? Sky.ink : Sky.dim,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
