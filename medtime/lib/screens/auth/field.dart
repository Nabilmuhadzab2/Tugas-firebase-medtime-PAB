import 'package:flutter/material.dart';
import 'package:medtime/core/constants/colors.dart';

Widget buildField({
  required String label,
  required IconData icon,
  required TextEditingController controller,
  required String hint,
  TextInputType keyboard = TextInputType.text,
  bool isPassword = false,
  bool obscure = false,
  VoidCallback? onToggle,
}) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppColors.primary,
          letterSpacing: 0.4,
        ),
      ),
      const SizedBox(height: 6),
      Container(
        height: 44,
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border.all(color: AppColors.primaryLight),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            const SizedBox(width: 12),
          
            Icon(icon, size: 18, color: AppColors.primary),
            const SizedBox(width: 10),
            Expanded(
          
              child: TextField(
                controller: controller,
                
                obscureText: isPassword ? obscure : false,
                keyboardType: keyboard,
                style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.primary,
                  fontWeight: FontWeight.w500,
                ),
                decoration: InputDecoration(
                  hintText: hint,
                  hintStyle: const TextStyle(
                    color: Colors.grey,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                  border: InputBorder.none,
                  isDense: true,
                ),
              ),
            ),
            if (isPassword)
              GestureDetector(
                onTap: onToggle,
                child: Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Icon(
                    obscure ? Icons.visibility_off : Icons.visibility,
                    size: 17,
                    color: AppColors.accent,
                  ),
                ),
              ),
          ],
        ),
      ),
    ],
  );
}