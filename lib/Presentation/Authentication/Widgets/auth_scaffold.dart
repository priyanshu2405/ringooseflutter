import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

/// Layout shared by the auth form screens: back button, padded content
/// inside a [Form], and [footer] pushed to the bottom of the screen when
/// there is spare space. Scrolls when the content is taller than the screen.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.formKey,
    required this.content,
    this.footer = const [],
    this.automaticallyImplyLeading = true,
    this.actions,
  });

  final GlobalKey<FormState> formKey;
  final List<Widget> content;
  final List<Widget> footer;
  final bool automaticallyImplyLeading;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: automaticallyImplyLeading,
        actions: actions,
      ),
      body: SafeArea(
        top: false,
        // No form-wide autovalidate: each field validates only itself once
        // the user edits it. The submit button validates all via [formKey].
        child: Form(
          key: formKey,
          child: CustomScrollView(
            slivers: [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(5.w, 1.h, 5.w, 3.h),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [...content, const Spacer(), ...footer],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
