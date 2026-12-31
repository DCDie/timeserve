# Чистое решение «выпускать ли в App Store», без сети. Самопроверка: ruby fastlane/decision.rb
module Decision
  # appVersionState / appStoreState из Spaceship::ConnectAPI::AppStoreVersion (fastlane 2.243).
  LIVE = %w[READY_FOR_DISTRIBUTION READY_FOR_SALE].freeze
  BUSY = %w[WAITING_FOR_REVIEW IN_REVIEW READY_FOR_REVIEW ACCEPTED WAITING_FOR_EXPORT_COMPLIANCE
            PENDING_DEVELOPER_RELEASE PENDING_APPLE_RELEASE PROCESSING_FOR_DISTRIBUTION PROCESSING_FOR_APP_STORE].freeze
  REJECTED = %w[REJECTED METADATA_REJECTED INVALID_BINARY DEVELOPER_REJECTED].freeze
  DRAFT = "PREPARE_FOR_SUBMISSION"

  Version = Struct.new(:number, :state, :build)

  def self.newest(versions)
    versions.max_by { |v| Gem::Version.new(v.number) }
  end

  # Возвращает [:release | :skip | :blocked, пояснение]. Незнакомое состояние — ошибка.
  def self.decide(event:, force:, dry_run:, versions:, changed:, replace: false)
    manual = event == "workflow_dispatch"
    force &&= manual
    replace &&= manual
    latest = newest(versions)
    if latest && !(LIVE + BUSY + REJECTED + [DRAFT]).include?(latest.state)
      raise "Незнакомое состояние версии #{latest.number}: #{latest.state.inspect} — нужен человек"
    end

    # Пробный прогон с force ничего не отправляет, поэтому собирать можно и во время проверки.
    busy = versions.find { |v| BUSY.include?(v.state) && !(replace && v.state == "WAITING_FOR_REVIEW") }
    if busy && !(force && dry_run)
      return [:skip, "Версия #{busy.number} в состоянии #{busy.state}: не трогаю, ежедневный запуск повторит"]
    end
    return [:release, "Запуск с force"] if force

    # DEVELOPER_REJECTED и черновик с билдом остаются после replace-запуска, упавшего после отмены проверки.
    if replace && latest && (%w[WAITING_FOR_REVIEW DEVELOPER_REJECTED].include?(latest.state) || (latest.state == DRAFT && latest.build))
      return [:release, "Замена версии #{latest.number} (#{latest.state})"]
    end

    if latest && REJECTED.include?(latest.state)
      return [:blocked, "Версия #{latest.number} отклонена (#{latest.state}): посмотрите сами, потом ручной запуск с force"]
    end
    if latest && latest.state == DRAFT && latest.build
      return [:blocked, "У черновика #{latest.number} уже выбран билд: отправьте его сами или запустите вручную с force"]
    end
    return [:skip, "Код приложения не менялся с последнего тега appstore-v*"] unless changed

    [:release, "Есть изменения в коде приложения"]
  end

  # pubspec — версия из pubspec.yaml; без неё берётся патч живой версии +1.
  def self.version(versions, pubspec: nil, replace: false)
    latest = newest(versions)
    return latest.number if !replace && latest && REJECTED.include?(latest.state)

    live = newest(versions.select { |v| LIVE.include?(v.state) })
    if pubspec
      if live && Gem::Version.new(pubspec) <= Gem::Version.new(live.number)
        raise "Версия в pubspec.yaml (#{pubspec}) не больше опубликованной (#{live.number})"
      end
      pubspec
    elsif live
      major, minor, patch = (live.number.split(".").map(&:to_i) + [0, 0]).first(3)
      "#{major}.#{minor}.#{patch + 1}"
    else
      latest ? latest.number : "1.0"
    end
  end

  # Всё, кроме сайта, документации, CI и тестов. pubspec_diff — вывод `git diff -U0` для pubspec.yaml:
  # если поменялась только строка version (бамп Android-сборки), это не изменение.
  def self.app_changed?(files, pubspec_diff)
    files = files.reject { |f| f.start_with?("site/", "docs/", ".github/", "fastlane/", "test/") || f.end_with?(".md") }
    lines = pubspec_diff.lines.grep(/^[+-](?!\+\+ |-- )/)
    files.delete("pubspec.yaml") if lines.all? { |l| l.match?(/^[+-]version:/) }
    !files.empty?
  end
end

if __FILE__ == $PROGRAM_NAME
  check = ->(ok) { raise "самопроверка не прошла: строка #{caller_locations(1, 1)[0].lineno}" unless ok }
  v = ->(number, state, build = nil) { Decision::Version.new(number, state, build) }
  act = lambda do |versions, changed: true, force: false, dry_run: false, event: "push", replace: false|
    Decision.decide(event: event, force: force, dry_run: dry_run, versions: versions, changed: changed, replace: replace)[0]
  end
  live = v.call("1.0", "READY_FOR_DISTRIBUTION")

  check.call(act.call([live]) == :release)
  check.call(act.call([v.call("1.0", "READY_FOR_SALE")]) == :release)
  check.call(act.call([live], changed: false) == :skip)
  check.call(act.call([live], changed: false, force: true, event: "workflow_dispatch") == :release)
  check.call(act.call([live], changed: false, force: true, event: "schedule") == :skip)
  Decision::BUSY.each do |state|
    check.call(act.call([live, v.call("1.0.1", state)], force: true, event: "workflow_dispatch") == :skip)
  end
  check.call(act.call([v.call("1.0", "IN_REVIEW")], force: true, dry_run: true, event: "workflow_dispatch") == :release)
  Decision::REJECTED.each do |state|
    check.call(act.call([live, v.call("1.0.1", state)]) == :blocked)
    check.call(act.call([live, v.call("1.0.1", state)], force: true, event: "workflow_dispatch") == :release)
  end
  check.call(act.call([live, v.call("1.0.1", "PREPARE_FOR_SUBMISSION")]) == :release)
  check.call(act.call([live, v.call("1.0.1", "PREPARE_FOR_SUBMISSION", true)]) == :blocked)
  check.call((act.call([live, v.call("1.0.1", "SOMETHING_NEW")]) rescue :error) == :error)
  check.call((act.call([v.call("1.0", nil)]) rescue :error) == :error)

  swap = ->(*versions, event: "workflow_dispatch") { act.call([live, *versions], changed: false, replace: true, event: event) }
  check.call(swap.call(v.call("1.0.1", "WAITING_FOR_REVIEW", true)) == :release)
  check.call(swap.call(v.call("1.0.1", "WAITING_FOR_REVIEW", true), event: "schedule") == :skip)
  (Decision::BUSY - ["WAITING_FOR_REVIEW"]).each { |state| check.call(swap.call(v.call("1.0.1", state)) == :skip) }
  check.call(swap.call(v.call("1.0.1", "DEVELOPER_REJECTED", true)) == :release)
  check.call(swap.call(v.call("1.0.1", "PREPARE_FOR_SUBMISSION", true)) == :release)
  %w[REJECTED METADATA_REJECTED].each { |state| check.call(swap.call(v.call("1.0.1", state)) == :blocked) }

  check.call(Decision.version([live]) == "1.0.1")
  check.call(Decision.version([v.call("1.0.9", "READY_FOR_SALE"), v.call("1.1", "PREPARE_FOR_SUBMISSION")]) == "1.0.10")
  check.call(Decision.version([live, v.call("1.0.1", "REJECTED")], pubspec: "1.0.5") == "1.0.1")
  check.call(Decision.version([v.call("1.0", "PREPARE_FOR_SUBMISSION")]) == "1.0")
  check.call(Decision.version([live, v.call("1.0.1", "DEVELOPER_REJECTED")], pubspec: "1.0.5", replace: true) == "1.0.5")
  check.call((Decision.version([live, v.call("1.0.1", "DEVELOPER_REJECTED")], pubspec: "1.0", replace: true) rescue :error) == :error)
  check.call(Decision.version([live], pubspec: "1.0.39") == "1.0.39")
  check.call((Decision.version([live], pubspec: "1.0") rescue :error) == :error)

  bump = "--- a/pubspec.yaml\n+++ b/pubspec.yaml\n@@ -19 +19 @@\n-version: 1.0.1+1\n+version: 1.0.2+2\n"
  check.call(Decision.app_changed?(%w[pubspec.yaml README.md site/a test/b .github/c fastlane/d], bump) == false)
  check.call(Decision.app_changed?(%w[pubspec.yaml], bump + "+  http: ^1.0.0\n"))
  check.call(Decision.app_changed?(%w[lib/main.dart pubspec.yaml], bump))
  puts "decision: ok"
end
