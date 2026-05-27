class ServiceEntry {
  const ServiceEntry({
    required this.name,
    required this.url,
    this.aliases = const [],
  });

  final String name;
  final String url;
  final List<String> aliases;

  bool matches(String query) {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) return true;
    return name.toLowerCase().contains(normalized) ||
        url.toLowerCase().contains(normalized) ||
        aliases.any((alias) => alias.toLowerCase().contains(normalized));
  }
}

const serviceCatalog = <ServiceEntry>[
  ServiceEntry(name: 'GitHub', url: 'https://github.com', aliases: ['гитхаб']),
  ServiceEntry(name: 'GitLab', url: 'https://gitlab.com'),
  ServiceEntry(name: 'Bitbucket', url: 'https://bitbucket.org'),
  ServiceEntry(name: 'Google', url: 'https://accounts.google.com'),
  ServiceEntry(name: 'Microsoft', url: 'https://login.microsoftonline.com'),
  ServiceEntry(name: 'Apple ID', url: 'https://appleid.apple.com'),
  ServiceEntry(
    name: 'Yandex',
    url:
        'https://passport.yandex.ru/pwl-yandex/auth/add?retpath=https%3A%2F%2Fid.yandex.ru%2F&noreturn=1&cause=auth',
  ),
  ServiceEntry(name: 'VK', url: 'https://vk.com'),
  ServiceEntry(name: 'Telegram', url: 'https://web.telegram.org'),
  ServiceEntry(name: 'Slack', url: 'https://slack.com/signin'),
  ServiceEntry(name: 'Notion', url: 'https://www.notion.so/login'),
  ServiceEntry(name: 'Figma', url: 'https://www.figma.com/login'),
  ServiceEntry(name: 'Trello', url: 'https://trello.com/login'),
  ServiceEntry(name: 'Atlassian', url: 'https://id.atlassian.com/login'),
  ServiceEntry(name: 'Dropbox', url: 'https://www.dropbox.com/login'),
  ServiceEntry(name: 'Cloudflare', url: 'https://dash.cloudflare.com/login'),
  ServiceEntry(name: 'Amazon', url: 'https://www.amazon.com'),
  ServiceEntry(name: 'AWS', url: 'https://signin.aws.amazon.com'),
  ServiceEntry(name: 'OpenAI', url: 'https://platform.openai.com'),
  ServiceEntry(name: 'ChatGPT', url: 'https://chatgpt.com'),
  ServiceEntry(name: 'Linear', url: 'https://linear.app/login'),
  ServiceEntry(name: 'Jira', url: 'https://id.atlassian.com/login'),
];

List<ServiceEntry> searchServices(String query, {int limit = 8}) {
  final matches = serviceCatalog.where((entry) => entry.matches(query)).toList()
    ..sort((a, b) {
      final q = query.trim().toLowerCase();
      final aStarts = a.name.toLowerCase().startsWith(q);
      final bStarts = b.name.toLowerCase().startsWith(q);
      if (aStarts != bStarts) return aStarts ? -1 : 1;
      return a.name.compareTo(b.name);
    });
  return matches.take(limit).toList();
}
