import 'package:flutter/material.dart';
import 'vault_core.dart';

final navKey = GlobalKey<NavigatorState>();

class Settings {
  static final ValueNotifier<ThemeMode> theme = ValueNotifier(ThemeMode.dark);
  static final ValueNotifier<String> lang = ValueNotifier('en');
  static final ValueNotifier<String> name = ValueNotifier('My Profile');
    static final ValueNotifier<String?> avatar = ValueNotifier(null);
  static bool lockOnLeave = true;
  static bool suspendLock = false;

  static void load() {
    final s = Vault.meta['_settings'];
    if (s is Map) {
      theme.value = s['light'] == true ? ThemeMode.light : ThemeMode.dark;
      lang.value = (s['lang'] ?? 'en').toString();
      name.value = (s['name'] ?? 'My Profile').toString();
            avatar.value = s['avatar']?.toString();
      lockOnLeave = s['lock'] != false;
    }
  }

  static void save() {
    Vault.meta['_settings'] = {
      'light': theme.value == ThemeMode.light,
      'lang': lang.value,
      'name': name.value,
            'avatar': avatar.value,
      'lock': lockOnLeave,
    };
    Vault.save();
  }
}

class LangScope extends InheritedWidget {
  final String lang;
  const LangScope({super.key, required this.lang, required super.child});
  @override
  bool updateShouldNotify(LangScope old) => old.lang != lang;
}

String tr(BuildContext c, String s) {
  final l = c.dependOnInheritedWidgetOfExactType<LangScope>()?.lang;
  return l == 'bn' ? (_bn[s] ?? s) : s;
    'Change photo': 'ছবি বদলান',
  'Remove photo': 'ছবি সরান',
}

// গ্যালারি পারমিশন/ডিলিট ডায়ালগের সময় অ্যাপ যেন লক না হয়
Future<T> noLock<T>(Future<T> Function() f) async {
  Settings.suspendLock = true;
  try {
    return await f();
  } finally {
    Future.delayed(
        const Duration(milliseconds: 1500), () => Settings.suspendLock = false);
  }
}

const _bn = <String, String>{
  'Photos': 'ছবি',
  'Videos': 'ভিডিও',
  'Backup': 'ব্যাকআপ',
  'files': 'টি ফাইল',
  'selected': 'টি বাছাই',
  'Hide': 'হাইড',
  'Hide files': 'হাইড করুন',
  'New folder': 'নতুন ফোল্ডার',
  'Folder name': 'ফোল্ডারের নাম',
  'Cancel': 'বাতিল',
  'Create': 'তৈরি করুন',
  'Yes': 'হ্যাঁ',
  'No': 'না',
  'Select all': 'সব বাছাই',
  'Unhide': 'আনহাইড',
  'Delete': 'ডিলিট',
  'Restore': 'রিস্টোর',
  'Permanent delete': 'চিরতরে ডিলিট',
  'Delete?': 'ডিলিট করবেন?',
  'Files will move to Backup.': 'ফাইলগুলো ব্যাকআপে যাবে।',
  'Delete forever?': 'চিরতরে মুছবেন?',
  'This cannot be undone.': 'এটা আর ফেরত পাওয়া যাবে না।',
  'Delete folder?': 'ফোল্ডার মুছবেন?',
  'Folder is not empty, empty it first': 'ফোল্ডারে ফাইল আছে, আগে খালি করুন',
  'Nothing here': 'কিছু নেই',
  'Allow gallery permission': 'গ্যালারির পারমিশন দিন',
  'Allow permission in Settings': 'সেটিংসে পারমিশন দিন',
  'files returned to gallery': 'টি ফাইল গ্যালারিতে ফেরত গেছে',
  'Restored to original folder': 'আগের ফোল্ডারে ফেরত গেছে',
  'Enter a new 4-digit PIN': 'নতুন ৪ ডিজিটের PIN দিন',
  'Enter PIN again': 'PIN আবার লিখুন',
  'Enter a 4-digit PIN': '৪ ডিজিটের PIN দিন',
  'PINs did not match, start again': 'PIN মেলেনি, আবার শুরু করুন',
  'Enter date of birth': 'জন্ম তারিখ দিন',
  'Use it to set a new PIN if you forget': 'PIN ভুলে গেলে এটা দিয়ে নতুন PIN সেট করবেন',
  'Pick a date': 'তারিখ বাছাই করুন',
  'Save': 'সেভ করুন',
  'OK': 'ঠিক আছে',
  'Date did not match': 'তারিখ মেলেনি',
  'Profile': 'প্রোফাইল',
  'Your name': 'আপনার নাম',
  'Edit name': 'নাম বদলান',
  'Dark mode': 'ডার্ক মোড',
  'Language': 'ভাষা',
  'Lock when leaving the app': 'অ্যাপ থেকে বের হলে লক',
  'Ask for PIN again after switching apps': 'অন্য অ্যাপে গেলে আবার PIN লাগবে',
  'Change PIN': 'PIN বদলান',
  'Change date of birth': 'জন্ম তারিখ বদলান',
  'Date of birth updated': 'জন্ম তারিখ আপডেট হয়েছে',
};
