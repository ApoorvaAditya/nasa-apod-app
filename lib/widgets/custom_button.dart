import 'package:flutter/material.dart';
import 'package:nasa_apod_app/constants.dart';
import 'package:nasa_apod_app/theme/tokens.dart';

class CustomButton extends StatelessWidget {
  final void Function()? onPressed;
  final String text;
  final Icon? icon;

  const CustomButton({
    required this.text,
    this.onPressed,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    if (icon != null) {
      return ElevatedButton.icon(
        icon: icon!,
        style: ElevatedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: Space.ms, horizontal: Space.ms),
          elevation: Depth.raised,
          foregroundColor: Colors.white,
          backgroundColor: const Color.fromRGBO(0, 24, 57, 1),
        ),
        label: Text(
          text,
        ),
        onPressed: onPressed,
      );
    }
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        elevation: Depth.raised,
        backgroundColor: const Color.fromRGBO(0, 24, 57, 1),
      ),
      onPressed: onPressed,
      child: Text(
        text,
        style: whiteTextStyle,
      ),
    );
  }
}
