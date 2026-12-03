_buildProfileMenuItem(Icons.bookmark, 'پیام‌های ذخیره شده', () {
  Navigator.push(context, MaterialPageRoute(builder: (_) =>
    ChatScreen(
      currentUser: widget.user,
      contactId: widget.user['id'],
      contactName: 'پیام‌های ذخیره شده',
    ),
  ));
}),