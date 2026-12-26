import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/neon/aktype_logo.dart';
import 'package:localsend_app/neon/neon.dart';

/// The logo with the app name below it.
class AppLogo extends StatelessWidget {
  const AppLogo();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 24),
          child: AktypeMark(width: 120),
        ),
        Text(t.appName, style: Neon.title(28), textAlign: TextAlign.center),
      ],
    );
  }
}
