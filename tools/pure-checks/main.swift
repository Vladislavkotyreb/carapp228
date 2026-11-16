import Foundation

// Проверки чистого слоя `AppMVP/Core/Pure`. Запуск — tools/run-pure-checks.sh.
//
// Это не XCTest: тестового таргета в проекте нет, а Xcode есть не на всякой
// машине. Здесь достаточно swiftc из Command Line Tools, поэтому проверки
// доступны везде и прямо сейчас.
//
// Побочный смысл важнее прямого: файлы `Core/Pure` компилируются здесь **без**
// SwiftUI, SwiftData и UIKit. Затащишь их туда — перестанет собираться этот
// прогон, а не приложение через неделю. Это и есть граница слоя.

var failures = 0
var checks = 0

func check<T: Equatable>(_ name: String, _ got: T, _ want: T) {
    checks += 1
    if got != want {
        failures += 1
        print("  ✗ \(name)\n      получили: \(got)\n      ожидали:  \(want)")
    }
}

func group(_ title: String, _ body: () -> Void) {
    print("\(title)")
    body()
}

// ---------------------------------------------------------------- PlateFormat

group("PlateFormat") {
    check("латиница становится кириллицей и пробелы расставляются",
          PlateFormat.format("b777op777"), "В 777 ОР 777")
    check("кириллица на входе проходит как есть",
          PlateFormat.format("в777ор777"), "В 777 ОР 777")
    check("уже отформатированный номер не ломается",
          PlateFormat.format("В 777 ОР 777"), "В 777 ОР 777")
    check("десятый значащий символ не влезает",
          PlateFormat.format("b777op7777"), "В 777 ОР 777")
    check("цифра на месте буквы отбрасывается",
          PlateFormat.significant("7777"), "")
    check("буква без кириллического двойника отбрасывается",
          PlateFormat.significant("Zв777ор777"), "В777ОР777")

    check("полный номер с трёхзначным регионом валиден",
          PlateFormat.isValid("b777op777"), true)
    check("двузначный регион валиден", PlateFormat.isValid("В 777 ОР 77"), true)
    check("однозначный регион невалиден", PlateFormat.isValid("В 777 ОР 7"), false)
    check("пустая строка невалидна", PlateFormat.isValid(""), false)

    let parts = PlateFormat.components("b777op777")
    check("разбор: буква", parts?.letter, "В")
    check("разбор: три цифры", parts?.digits, "777")
    check("разбор: две буквы", parts?.letters, "ОР")
    check("разбор: регион", parts?.region, "777")
    check("разбор двузначного региона",
          PlateFormat.components("В777ОР77")?.region, "77")
    check("короткий номер не разбирается",
          PlateFormat.components("В777ОР7")?.region, nil)
}

// ---------------------------------------------------------------- ServiceMath

group("ServiceMath") {
    check("без истории ТО — полный интервал",
          ServiceMath.kmUntilService(odometer: 50_000, serviceMileages: []), 10_000)
    check("проехали половину интервала",
          ServiceMath.kmUntilService(odometer: 55_000, serviceMileages: [50_000]), 5_000)
    check("просроченное ТО показывает 0, а не долг",
          ServiceMath.kmUntilService(odometer: 65_000, serviceMileages: [50_000]), 0)
    check("отсчёт идёт от самого свежего ТО, а не от последнего в массиве",
          ServiceMath.kmUntilService(odometer: 52_000,
                                     serviceMileages: [40_000, 50_000, 45_000]), 8_000)
    check("ровно на интервале — 0",
          ServiceMath.kmUntilService(odometer: 60_000, serviceMileages: [50_000]), 0)
    check("ТО на пробеге выше одометра — не больше интервала",
          ServiceMath.kmUntilService(odometer: 210_001,
                                     serviceMileages: [0, 0, 100_000_000]), 10_000)
    check("…и полоса тогда пустая, как у только что обслуженной",
          ServiceMath.progress(odometer: 210_001, serviceMileages: [100_000_000]), 0)

    check("правка пробега: не меньше последнего ТО",
          ServiceMath.odometerProblem(150_000, serviceMileages: [100_000, 160_000]),
          .belowService(160_000))
    check("правка пробега: ровно как на ТО — можно",
          ServiceMath.odometerProblem(160_000, serviceMileages: [160_000]), nil)
    check("правка пробега: без истории ТО ограничения снизу нет",
          ServiceMath.odometerProblem(5, serviceMileages: []), nil)
    check("правка пробега: пустое поле при истории ТО — ноль, нельзя",
          ServiceMath.odometerProblem(nil, serviceMileages: [5_000]), .belowService(5_000))
    check("правка пробега: выше потолка нельзя",
          ServiceMath.odometerProblem(ServiceMath.maxMileage + 1, serviceMileages: []), .tooHigh)
    check("правка пробега: потолок сам по себе можно",
          ServiceMath.odometerProblem(ServiceMath.maxMileage, serviceMileages: []), nil)
    check("правка пробега: ТО записано выше потолка — называем это ТО",
          ServiceMath.odometerProblem(210_001, serviceMileages: [100_000_000]),
          .belowService(100_000_000))

    check("прогресс: половина", ServiceMath.progress(odometer: 55_000,
                                                     serviceMileages: [50_000]), 0.5)
    check("прогресс не переваливает за 1",
          ServiceMath.progress(odometer: 70_000, serviceMileages: [50_000]), 1.0)
    check("одометр меньше пробега на ТО — прогресс 0, а не отрицательный",
          ServiceMath.progress(odometer: 45_000, serviceMileages: [50_000]), 0.0)
    check("без истории прогресс 0",
          ServiceMath.progress(odometer: 50_000, serviceMileages: []), 0.0)

    check("итого по пустой истории", ServiceMath.totalSpent(amounts: []), 0)
    check("итого по работам", ServiceMath.totalSpent(amounts: [12_000, 3_500, 450]), 15_950)

    check("одометр не опускается ниже текущего",
          ServiceMath.odometerAfterService(current: 50_000, serviceMileage: 48_000), 50_000)
    check("ТО с большим пробегом поднимает одометр",
          ServiceMath.odometerAfterService(current: 50_000, serviceMileage: 52_000), 52_000)

    // Напоминание о ТО: не чаще раза в неделю, раньше — только если стало хуже.
    let sent = Date(timeIntervalSinceReferenceDate: 800_000_000)
    let hour: TimeInterval = 3600
    let close = ServiceMath.ReminderMark(stage: .close, sentAt: sent)
    let due = ServiceMath.ReminderMark(stage: .due, sentAt: sent)
    check("напоминание: зелёная зона — снять",
          ServiceMath.reminderStep(kmLeft: 6_000, mark: close, now: sent), .clear)
    check("напоминание: жёлтая зона — тоже снять",
          ServiceMath.reminderStep(kmLeft: 1_000, mark: close, now: sent), .clear)
    check("напоминание: первый раз в красной зоне",
          ServiceMath.reminderStep(kmLeft: 999, mark: nil, now: sent), .send(.close))
    check("напоминание: первый раз, пробег уже вышел",
          ServiceMath.reminderStep(kmLeft: 0, mark: nil, now: sent), .send(.due))
    check("напоминание: через час после прошлого — молчать",
          ServiceMath.reminderStep(kmLeft: 0, mark: due, now: sent + hour), .wait)
    check("напоминание: пробег сменился, зона та же — молчать",
          ServiceMath.reminderStep(kmLeft: 400, mark: close, now: sent + hour), .wait)
    check("напоминание: за секунду до недели — молчать",
          ServiceMath.reminderStep(kmLeft: 0, mark: due,
                                   now: sent + ServiceMath.reminderGap - 1), .wait)
    check("напоминание: неделя прошла — повторить",
          ServiceMath.reminderStep(kmLeft: 0, mark: due,
                                   now: sent + ServiceMath.reminderGap), .send(.due))
    check("напоминание: пробег вышел раньше недели — сказать сразу",
          ServiceMath.reminderStep(kmLeft: 0, mark: close, now: sent + hour), .send(.due))
    check("напоминание: одометр поправили вниз — не повторять",
          ServiceMath.reminderStep(kmLeft: 500, mark: due, now: sent + hour), .wait)
    check("напоминание: отметка из будущего не затыкает",
          ServiceMath.reminderStep(kmLeft: 0, mark: due, now: sent - hour), .send(.due))
}

// ---------------------------------------------------------------- MarketPrice

group("MarketPrice") {
    check("полный VIN пригоден для оценки",
          MarketPrice.canEstimate(vin: "XTAGFL110MY463366"), true)
    check("замаскированный VIN не пригоден",
          MarketPrice.canEstimate(vin: "XTA****10MY463366"), false)
    check("короткий VIN не пригоден",
          MarketPrice.canEstimate(vin: "423423432FRFRIFR"), false)
    check("без VIN оценки нет", MarketPrice.canEstimate(vin: nil), false)

    let now = Date(timeIntervalSince1970: 1_800_000_000)
    check("без даты обновление нужно",
          MarketPrice.needsRefresh(updatedAt: nil, now: now), true)
    check("свежая оценка не переспрашивается",
          MarketPrice.needsRefresh(updatedAt: now.addingTimeInterval(-3600), now: now), false)
    check("недельная оценка устарела",
          MarketPrice.needsRefresh(updatedAt: now.addingTimeInterval(-MarketPrice.refreshInterval), now: now), true)
}

// ------------------------------------------------------------ ServiceDocParse

group("ServiceDocParse") {
    // Мини-наряд фрагментами Vision: шапка, авто, две строки работ, запчасть,
    // итоги. y растёт снизу вверх, как в Vision.
    let doc = ServiceDocParse.parse([
        OCRFragment("ЗАКАЗ-НАРЯД № 1042 от 14.08.2026", minX: 0.1, midY: 0.95),
        OCRFragment("Lexus RX, пробег 92 450 км", minX: 0.1, midY: 0.90),
        OCRFragment("1 Замена масла ДВС", minX: 0.05, midY: 0.80),
        OCRFragment("1 200,00", minX: 0.8, midY: 0.80),
        OCRFragment("2 Диагностика подвески", minX: 0.05, midY: 0.75),
        OCRFragment("800", minX: 0.8, midY: 0.75),
        OCRFragment("Масло Mobil 5W-30 4л", minX: 0.05, midY: 0.65),
        OCRFragment("4 500", minX: 0.8, midY: 0.65),
        OCRFragment("Итого работы", minX: 0.05, midY: 0.55),
        OCRFragment("2 000", minX: 0.8, midY: 0.55),
        OCRFragment("Всего к оплате: 6 500 руб.", minX: 0.05, midY: 0.45)
    ])
    check("дата из шапки", doc.day == 14 && doc.month == 8 && doc.year == 2026, true)
    check("пробег из строки авто", doc.mileage, 92_450)
    check("три строки таблиц, итоги отсеяны", doc.works,
          [ParsedWork(title: "Замена масла ДВС", amount: 1200),
           ParsedWork(title: "Диагностика подвески", amount: 800),
           ParsedWork(title: "Масло Mobil 5W-30 4л", amount: 4500)])
    check("итог — наибольший из итогов", doc.total, 6500)

    // Тот же бланк построчным потоком текстового PDF: координат нет,
    // каждая строка — отдельный ряд.
    let flat = ServiceDocParse.parse([
        OCRFragment("Заказ-наряд от 03.02.25", midY: 6),
        OCRFragment("Пробег: 15000 км", midY: 5),
        OCRFragment("Замена колодок 3 400,50", midY: 4),
        OCRFragment("ИТОГО: 3 400,50", midY: 3)
    ])
    check("построчный поток: дата с двузначным годом",
          flat.day == 3 && flat.month == 2 && flat.year == 2025, true)
    check("построчный поток: работа с копейками",
          flat.works, [ParsedWork(title: "Замена колодок", amount: 3400)])
    check("построчный поток: пробег", flat.mileage, 15_000)

    check("хвостовая сумма с разрядами", ServiceDocParse.trailingAmount(of: "Мойка 1 500"), 1500)
    check("строка без суммы — не работа", ServiceDocParse.trailingAmount(of: "Гарантия на работы"), nil)
    check("телефон не принимается за работу",
          ServiceDocParse.parse([OCRFragment("Телефон 79001234567", midY: 1)]).works, [])
    check("хвост госномера не принимается за сумму",
          ServiceDocParse.parse([OCRFragment("Автомобиль: Lexus RX Гос. номер: В 777 ОР 777", midY: 1)]).works, [])
}

// --------------------------------------------------------------- NumberFormat

group("NumberFormat") {
    check("маска ввода группирует на лету",
          NumberFormat.groupedInput("1200000"), NumberFormat.grouped(1_200_000))
    check("маска терпит уже отформатированное",
          NumberFormat.groupedInput(NumberFormat.grouped(92_450)), NumberFormat.grouped(92_450))
    check("маска отбрасывает нецифры и пустоту",
          NumberFormat.groupedInput("абв"), "")
    check("десятая цифра не влезает",
          NumberFormat.groupedInput("1234567890"), NumberFormat.grouped(123_456_789))
    check("маска пробега: цифра сверх потолка не печатается",
          NumberFormat.mileageInput("2000001"), NumberFormat.grouped(200_000))
    check("маска пробега: потолок печатается",
          NumberFormat.mileageInput("2000000"), NumberFormat.grouped(2_000_000))
    check("маска пробега: вставка 100 000 000 обрезается до семи цифр под потолком",
          NumberFormat.mileageInput("100000000"), NumberFormat.grouped(1_000_000))
    check("маска пробега: обычный пробег как есть",
          NumberFormat.mileageInput("210001"), NumberFormat.grouped(210_001))
    check("правка пробега: текущий выше потолка в поле не подставляется",
          NumberFormat.mileageDraft(9_000_010), "")
    check("правка пробега: обычный текущий подставляется",
          NumberFormat.mileageDraft(210_001), NumberFormat.grouped(210_001))

    let nbsp = "\u{00A0}"
    check("разряды через неразрывный пробел",
          NumberFormat.grouped(9_000_000), "9\(nbsp)000\(nbsp)000")
    check("три цифры не разделяются", NumberFormat.grouped(999), "999")
    check("ноль", NumberFormat.grouped(0), "0")

    check("разбор строки с валютой", NumberFormat.digits("12 000 ₽"), 12_000)
    check("пустая строка — nil", NumberFormat.digits(""), nil)
    check("строка без цифр — nil", NumberFormat.digits("₽"), nil)
    check("минус отбрасывается: пробег отрицательным не бывает",
          NumberFormat.digits("-500"), 500)
    check("запасное значение подставляется",
          NumberFormat.digits("абв", or: 42), 42)
    check("запасное значение не мешает разбору",
          NumberFormat.digits("777", or: 42), 777)

    // Главная проверка пары: разбор обязан понимать то, что напечатал вывод.
    // Разделитель там неразрывный, и обычный `filter` его не заметил бы.
    check("вывод и разбор сходятся на неразрывном пробеле",
          NumberFormat.digits(NumberFormat.grouped(1_234_567)), 1_234_567)
}

// ------------------------------------------------------------- IssuesPhase

group("IssuesPhase.of") {
    check("покой без истории — пустой экран",
          IssuesPhase.of(activity: .idle, hasHistory: false), .empty)
    check("покой с историей — экран с историей",
          IssuesPhase.of(activity: .idle, hasHistory: true), .history)
    check("запись на пустом экране идёт на месте, без модалки",
          IssuesPhase.of(activity: .recording, hasHistory: false), .recordingInline)
    check("запись поверх истории — модалка",
          IssuesPhase.of(activity: .recording, hasHistory: true), .recordingModal)
    check("разбор выглядит одинаково без истории",
          IssuesPhase.of(activity: .analyzing, hasHistory: false), .analyzing)
    check("разбор выглядит одинаково с историей",
          IssuesPhase.of(activity: .analyzing, hasHistory: true), .analyzing)

    // Каждая фаза обязана быть достижимой. Фаза, которую не производит ни одно
    // сочетание, — кадр в галерее, которого в приложении не бывает: галерея
    // объявляет себя полным набором состояний и врёт.
    var reachable: Set<IssuesPhase> = []
    for activity in IssuesActivity.allCases {
        for hasHistory in [true, false] {
            reachable.insert(IssuesPhase.of(activity: activity, hasHistory: hasHistory))
        }
    }
    check("каждая фаза достижима из какого-то состояния",
          Set(IssuesPhase.allCases).subtracting(reachable).map(\.rawValue).sorted(), [])

    // Обратное тоже: фаза, которой нет в типе, не может быть произведена —
    // это гарантирует компилятор, а здесь фиксируется число.
    check("сочетаний шесть, фаз пять", reachable.count, IssuesPhase.allCases.count)

    // Модалка появляется ровно там, где раньше стояло `isRecording && hasHistory`.
    // Правило переехало в тип, и вот доказательство, что смысл не поменялся.
    for activity in IssuesActivity.allCases {
        for hasHistory in [true, false] {
            let phase = IssuesPhase.of(activity: activity, hasHistory: hasHistory)
            check("модалка = запись и есть история (\(activity.rawValue), \(hasHistory))",
                  phase == .recordingModal, activity == .recording && hasHistory)
        }
    }
}

// ------------------------------- Эквивалентность старой и новой машин ------
//
// `IssuesScreen` переведён с двух булевых на одно значение. Собрать
// приложение на этой машине нечем, поэтому равенство поведения доказывается
// здесь: обе машины прогоняются на всех последовательностях событий, и на
// каждом шаге сравниваются те два флага, которые читает вёрстка.
//
// Модели — копии кода переходов, а не импорт: `IssuesScreen` живёт в SwiftUI
// и сюда не собирается. Расхождение модели с кодом ловится глазами при
// правке, и это записано как ограничение.

enum UIEvent: String, CaseIterable {
    case tap        // нажатие «Слушать» / «Стоп»
    case finish     // разбор вернул ответ
    case disappear  // ушли с раздела
}

/// Как было: два независимых флага.
struct OldMachine {
    var rec = false
    var ana = false
    /// Настроен ли сервер: без него разбор не начинается вовсе.
    let configured: Bool

    mutating func handle(_ event: UIEvent) {
        switch event {
        case .tap:
            if rec { rec = false; if configured { ana = true } }
            else { rec = true }
        case .finish:
            if ana { ana = false }
        case .disappear:
            break   // флаги оставались как есть — отсюда и залипание
        }
    }
}

/// Как стало: одно значение.
struct NewMachine {
    var activity: IssuesActivity = .idle
    let configured: Bool

    var rec: Bool { activity == .recording }
    var ana: Bool { activity == .analyzing }

    mutating func handle(_ event: UIEvent) {
        switch event {
        case .tap:
            if rec { activity = .idle; if configured { activity = .analyzing } }
            else { activity = .recording }
        case .finish:
            if ana { activity = .idle }
        case .disappear:
            activity = .idle
        }
    }
}

group("IssuesScreen: старая и новая машины состояний") {
    // Кнопка отключена на время разбора (`.disabled(isAnalyzing)`), поэтому
    // нажатие в этот момент недостижимо и в переборе не порождается.
    func sequences(_ depth: Int) -> [[UIEvent]] {
        guard depth > 0 else { return [[]] }
        return sequences(depth - 1).flatMap { tail in
            UIEvent.allCases.map { [$0] + tail }
        }
    }

    for configured in [true, false] {
        var mismatches: [String] = []
        var reachedAnalyzing = false
        for seq in sequences(6) {
            var old = OldMachine(configured: configured)
            var new = NewMachine(configured: configured)
            var sawDisappear = false
            for event in seq {
                if event == .tap && old.ana { continue }   // кнопка отключена
                if event == .disappear { sawDisappear = true }
                old.handle(event)
                new.handle(event)
                if new.ana { reachedAnalyzing = true }
                // До ухода с раздела поведение обязано совпадать полностью.
                if !sawDisappear && (old.rec != new.rec || old.ana != new.ana) {
                    mismatches.append("\(seq.map(\.rawValue).joined(separator: ">")) "
                                      + "старая(\(old.rec),\(old.ana)) "
                                      + "новая(\(new.rec),\(new.ana))")
                }
            }
        }
        check("поведение совпадает на всех последовательностях "
              + "(сервер \(configured ? "настроен" : "не настроен"))",
              mismatches.first, nil)
        check("разбор вообще достижим в переборе (сервер \(configured))",
              reachedAnalyzing, configured)
    }

    // Единственное намеренное расхождение — уход с раздела. Старая машина
    // оставляла флаг, и кнопка возвращалась отключённой навсегда.
    var old = OldMachine(configured: true)
    var new = NewMachine(configured: true)
    for event in [UIEvent.tap, .tap, .disappear] { old.handle(event); new.handle(event) }
    check("старая машина залипала в разборе после ухода", old.ana, true)
    check("новая возвращается в покой", new.activity, .idle)

    var oldRec = OldMachine(configured: true)
    var newRec = NewMachine(configured: true)
    for event in [UIEvent.tap, .disappear] { oldRec.handle(event); newRec.handle(event) }
    check("старая машина залипала в записи после ухода", oldRec.rec, true)
    check("новая возвращается в покой и здесь", newRec.activity, .idle)

    // Незаконное сочетание в новой машине невыразимо по построению: проверяем,
    // что перебор его действительно ни разу не производит.
    var illegal = 0
    for seq in sequences(6) {
        var m = NewMachine(configured: true)
        for event in seq {
            if event == .tap && m.ana { continue }
            m.handle(event)
            if m.rec && m.ana { illegal += 1 }
        }
    }
    check("«записываю и разбираю» не встречается ни разу", illegal, 0)
}

// ------------------------- Эквивалентность модалок «Машины» ---------------
//
// Пять булевых стали одним слотом. Тот же приём проверки, что и у «Ошибок»:
// обе машины прогоняются на всех последовательностях событий, и сравниваются
// те пять флагов, которые читают presentation-API.
//
// Здесь машины эквивалентны **не везде**, и это ожидаемо: старая умела
// держать две шторки открытыми сразу, новая — нет. Проверка разделяет два
// случая: пока старое состояние законно (открыто не больше одной), поведение
// обязано совпадать; расхождения обязаны быть только там, где старое
// состояние было незаконным.

enum CarEvent: String, CaseIterable {
    case tapAddService     // «Добавить ТО» → выбор способа
    case choosePhoto       // в выборе способа: фото/PDF
    case chooseManual      // в выборе способа: вручную
    case closeService      // закрыли форму ТО (крестиком или сохранением)
    case swipeToAddCar     // свайп на страницу «Добавить авто»
    case closeAddCar       // закрыли шторку авто
    case tapDelete         // «Удалить авто»
    case dismissDelete     // закрыли подтверждение
    case editRecord        // тап по записи истории → правка
    case closePicker       // пикер фото закрылся
}

/// Как было: пять независимых флагов.
struct OldSheets {
    var choice = false, service = false, addCar = false
    var picker = false, delete = false

    var openCount: Int {
        [choice, service, addCar, picker, delete].filter { $0 }.count
    }

    mutating func handle(_ event: CarEvent) {
        switch event {
        case .tapAddService: choice = true
        case .choosePhoto:   choice = false; picker = true
        case .chooseManual:  choice = false; service = true
        case .closeService:  service = false
        case .swipeToAddCar: addCar = true
        case .closeAddCar:   addCar = false
        case .tapDelete:     delete = true
        case .dismissDelete: delete = false
        case .editRecord:    service = true
        case .closePicker:   picker = false
        }
    }
}

/// Как стало: один слот.
struct NewSheets {
    var slot: CarSheet = .closed

    var choice: Bool  { slot == .serviceChoice }
    var service: Bool { slot == .service }
    var addCar: Bool  { slot == .addCar }
    var picker: Bool  { slot == .photoPicker }
    var delete: Bool  { slot == .deleteConfirm }

    var openCount: Int {
        [choice, service, addCar, picker, delete].filter { $0 }.count
    }

    /// Закрытие сбрасывает слот, только если закрывают именно эту шторку.
    mutating func close(_ kind: CarSheet) { if slot == kind { slot = .closed } }

    mutating func handle(_ event: CarEvent) {
        switch event {
        case .tapAddService: slot = .serviceChoice
        case .choosePhoto:   slot = .photoPicker
        case .chooseManual:  slot = .service
        case .closeService:  close(.service)
        case .swipeToAddCar: slot = .addCar
        case .closeAddCar:   close(.addCar)
        case .tapDelete:     slot = .deleteConfirm
        case .dismissDelete: close(.deleteConfirm)
        case .editRecord:    slot = .service
        case .closePicker:   close(.photoPicker)
        }
    }
}

group("CarMainView: пять флагов против одного слота") {
    var mismatchesWhileLegal: [String] = []
    var illegalOldStates = 0
    var illegalNewStates = 0
    var sequencesChecked = 0

    // Перебор по всем последовательностям длиной 4 из десяти событий:
    // 10 000 штук, каждое состояние сравнивается на каждом шаге.
    let events = CarEvent.allCases
    for a in events { for b in events { for c in events { for d in events {
        var old = OldSheets()
        var new = NewSheets()
        var oldWasIllegal = false
        sequencesChecked += 1
        for event in [a, b, c, d] {
            old.handle(event)
            new.handle(event)
            if old.openCount > 1 { oldWasIllegal = true; illegalOldStates += 1 }
            if new.openCount > 1 { illegalNewStates += 1 }
            if !oldWasIllegal {
                let same = old.choice == new.choice && old.service == new.service
                    && old.addCar == new.addCar && old.picker == new.picker
                    && old.delete == new.delete
                if !same {
                    mismatchesWhileLegal.append(
                        [a, b, c, d].map(\.rawValue).joined(separator: ">"))
                }
            }
        }
    }}}}

    check("пока старое состояние законно, поведение совпадает",
          mismatchesWhileLegal.first, nil)
    check("новая машина не открывает две шторки никогда", illegalNewStates, 0)
    check("старая машина открывала две сразу", illegalOldStates > 0, true)
    check("перебор действительно прошёл", sequencesChecked, 10_000)

    // Закрытие не должно гасить чужую шторку: закрыли форму ТО, пока открыт
    // пикер, — пикер обязан остаться. Без проверки `slot == kind` в `close`
    // ровно здесь и ломалось бы.
    var s = NewSheets()
    s.handle(.tapAddService)
    s.handle(.choosePhoto)
    s.handle(.closeService)
    check("закрытие чужой шторки не трогает открытую", s.slot, .photoPicker)

    // Замена одной шторки другой — одно действие, а не «закрыть и открыть».
    var t = NewSheets()
    t.handle(.tapAddService)
    t.handle(.chooseManual)
    check("выбор «вручную» заменяет шторку одним переходом", t.slot, .service)
    check("и не оставляет выбор способа открытым", t.choice, false)
}

// ------------------------------------------------------------------- MapGeo

group("MapGeo") {
    let kremlin = GeoPoint(latitude: 55.75, longitude: 37.62)

    check("до себя же — ноль",
          MapGeo.meters(from: kremlin, to: kremlin), 0)
    check("сотая градуса по широте — 1112 м",
          Int(MapGeo.meters(from: kremlin,
                            to: GeoPoint(latitude: 55.76, longitude: 37.62)).rounded()),
          1112)
    // Меридианы сходятся: на широте Москвы та же сотая градуса по долготе
    // короче почти вдвое. Проверка ловит перепутанные местами широту и долготу —
    // ошибку, которая на глаз не видна, потому что расстояние всё равно похоже
    // на правду.
    check("сотая градуса по долготе на широте Москвы — 626 м",
          Int(MapGeo.meters(from: kremlin,
                            to: GeoPoint(latitude: 55.75, longitude: 37.63)).rounded()),
          626)
    check("расстояние симметрично",
          MapGeo.meters(from: kremlin, to: GeoPoint(latitude: 59.94, longitude: 30.31))
            == MapGeo.meters(from: GeoPoint(latitude: 59.94, longitude: 30.31), to: kremlin),
          true)
    check("Москва — Петербург, километров",
          Int((MapGeo.meters(from: kremlin,
                             to: GeoPoint(latitude: 59.94, longitude: 30.31)) / 1000).rounded()),
          635)

    check("метры округляются до десятков", MapGeo.distanceLabel(meters: 347), "350\u{00A0}м")
    check("ноль не показывается нулём", MapGeo.distanceLabel(meters: 0), "10\u{00A0}м")
    check("отрицательного расстояния не бывает",
          MapGeo.distanceLabel(meters: -5), "10\u{00A0}м")
    check("перед километром — метры", MapGeo.distanceLabel(meters: 949), "950\u{00A0}м")
    check("километры с десятыми", MapGeo.distanceLabel(meters: 1240), "1,2\u{00A0}км")
    check("десятая доля округляется вверх",
          MapGeo.distanceLabel(meters: 1260), "1,3\u{00A0}км")
    check("от десяти километров — целые", MapGeo.distanceLabel(meters: 15_400), "15\u{00A0}км")
    check("разряды через неразрывный пробел",
          MapGeo.distanceLabel(meters: 1_234_000), "1\u{00A0}234\u{00A0}км")
    // Единица не должна отрываться от числа переносом: тот же неразрывный
    // пробел, что и в `NumberFormat.grouped`.
    check("между числом и единицей неразрывный пробел",
          MapGeo.distanceLabel(meters: 1240).contains(" "), false)

    check("регистр и кавычки не меняют названия",
          MapGeo.normalized("ШИНОМОНТАЖ „24“"), MapGeo.normalized("Шиномонтаж 24"))
    check("«ё» и «е» — одно и то же",
          MapGeo.normalized("Автосервис На Ёлочной"), "автосервис на елочной")
    check("лишние пробелы схлопываются",
          MapGeo.normalized("  СТО   у  дома "), "сто у дома")

    let found = GeoPoint(latitude: 55.75, longitude: 37.62)
    let saved = GeoPoint(latitude: 55.751, longitude: 37.62)      // 111 м
    let faraway = GeoPoint(latitude: 55.752, longitude: 37.62)    // 222 м

    check("то же место с разбросом координат — одно место",
          MapGeo.isSamePlace(found, title: "Шиномонтаж 24",
                             saved, title: "шиномонтаж 24"), true)
    check("дальше порога — уже другое место",
          MapGeo.isSamePlace(found, title: "Шиномонтаж 24",
                             faraway, title: "Шиномонтаж 24"), false)
    // Одно название на два заведения в соседних домах — обычное дело у сетей,
    // и близость сама по себе местом не считается.
    check("разные названия рядом не склеиваются",
          MapGeo.isSamePlace(found, title: "Шиномонтаж 24",
                             saved, title: "Автосервис у дома"), false)
    check("точка совпадает сама с собой",
          MapGeo.isSamePlace(found, title: "СТО", found, title: "СТО"), true)

    // Карточка над точкой: экран 393 × 852, свободно от 170 до 740.
    let room = CalloutRoom(top: 170, bottom: 740, leading: 16, trailing: 377)
    func shift(_ x: Double, _ y: Double, w: Double = 264, h: Double = 240) -> ScreenShift {
        MapGeo.calloutShift(pin: (x, y), card: (w, h), lift: 22, below: 28, room: room)
    }
    check("влезает — карта стоит", shift(200, 600), .zero)
    check("точка у поиска — уезжает вниз ровно на нехватку",
          shift(200, 300), ScreenShift(dx: 0, dy: 132))
    check("точка под кнопками — поднимается до них",
          shift(200, 800), ScreenShift(dx: 0, dy: -88))
    check("у левого края — сдвиг вправо на полкарточки",
          shift(40, 600), ScreenShift(dx: 108, dy: 0))
    check("у правого края — влево",
          shift(380, 600), ScreenShift(dx: -135, dy: 0))
    check("карточка во всю ширину — точка по центру",
          shift(60, 600, w: 361), ScreenShift(dx: 136.5, dy: 0))
    check("шире свободного — тоже по центру, без качелей",
          shift(60, 600, w: 400), ScreenShift(dx: 136.5, dy: 0))
    // Выше свободного места: видна карточка, точка уходит под кнопки.
    check("карточка выше места — прижата к поиску",
          shift(200, 600, h: 600), ScreenShift(dx: 0, dy: 192))
    check("сдвиг меньше точки — не сдвиг",
          ScreenShift(dx: 0.4, dy: -0.6).isNegligible, true)
    check("сдвиг в точку — уже сдвиг",
          ScreenShift(dx: 0, dy: 1).isNegligible, false)
}

// -------------------------------------------------------------------- Garage

group("Garage") {
    check("лимит поиска — две машины", Garage.plateCarLimit, 2)
    check("первый поиск доступен", Garage.canAddByPlate(plateCarCount: 0), true)
    check("вторая машина по номеру", Garage.canAddByPlate(plateCarCount: 1), true)
    check("третья по номеру недоступна", Garage.canAddByPlate(plateCarCount: 2), false)
    check("старые машины сверх лимита", Garage.canAddByPlate(plateCarCount: 5), false)
    check("владелец без лимита", Garage.canAddByPlate(plateCarCount: 5, isOwnerBuild: true), true)
}

// ------------------------------------------------------------- LegalDocument

group("LegalDocument") {
    for document in LegalDocument.allCases {
        check("\(document.rawValue): есть разделы", document.sections.isEmpty, false)
        check("\(document.rawValue): пустых разделов нет",
              document.sections.allSatisfy { !$0.blocks.isEmpty }, true)
        check("\(document.rawValue): заголовки разделов не повторяются",
              Set(document.sections.map(\.title)).count, document.sections.count)
        check("\(document.rawValue): реквизиты оператора на месте",
              document.sections.contains { $0.blocks.contains(.text(LegalDocument.operatorLine)) }, true)
    }
    // Каждое разрешение из Info.plist описано в политике: запрос без
    // объяснения в ней — повод для отказа на ревью.
    let privacy = LegalDocument.privacy.sections.flatMap(\.blocks).map { block -> String in
        switch block {
        case .text(let text): return text
        case .item(let lead, let text): return lead + " " + text
        }
    }.joined(separator: " ").replacingOccurrences(of: "\u{00A0}", with: " ")
    for permission in ["Геопозиция", "Движение и фитнес", "Микрофон", "Уведомления"] {
        check("политика объясняет разрешение «\(permission)»", privacy.contains(permission), true)
    }
    check("в политике почта для запросов", privacy.contains(DeveloperContact.email), true)
    check("Telegram — без «@» в адресе",
          DeveloperContact.telegramURL?.absoluteString, "https://t.me/vldnt222")
    check("письмо — с темой Beepy",
          DeveloperContact.mailURL?.absoluteString, "mailto:kotvlad2016@gmail.com?subject=Beepy")
}

// -------------------------------------------------------------- MapPhase.of

group("MapPhase.of") {
    check("без ключа — объяснение вместо карты",
          MapPhase.of(mode: .map, hasKey: false, hasPlaces: true), .noKey)
    check("без ключа список тоже не показывается",
          MapPhase.of(mode: .list, hasKey: false, hasPlaces: true), .noKey)
    check("карта с ключом — живая карта",
          MapPhase.of(mode: .map, hasKey: true, hasPlaces: false), .live)
    check("список с местами",
          MapPhase.of(mode: .list, hasKey: true, hasPlaces: true), .list)
    check("список без мест — пустое состояние",
          MapPhase.of(mode: .list, hasKey: true, hasPlaces: false), .listEmpty)

    // Пустота карты — не состояние: на ней всё равно есть сама карта. Пустой
    // бывает только подача списком, и проверка держит это различие.
    check("на карте пустоты не бывает",
          MapPhase.of(mode: .map, hasKey: true, hasPlaces: false), .live)

    var reachable: Set<MapPhase> = []
    for mode in MapMode.allCases {
        for hasKey in [true, false] {
            for hasPlaces in [true, false] {
                reachable.insert(MapPhase.of(mode: mode, hasKey: hasKey, hasPlaces: hasPlaces))
            }
        }
    }
    check("каждая фаза достижима",
          Set(MapPhase.allCases).subtracting(reachable).map(\.rawValue).sorted(), [])
}

// ------------------------------------------------------------ UIStateCatalog

group("UIStateCatalog") {
    let ids = UIStateCatalog.all.map(\.id)

    // Главная проверка: каталог обязан совпадать с типами. Добавил случай
    // в enum — здесь краснеет, пока у случая нет кадра. Без этого «все
    // состояния» через месяц восстанавливают по памяти, и экраны теряются.
    let have = Set(ids)
    let want = Set(UIStateCatalog.required)
    check("у каждого случая типа есть состояние в каталоге",
          want.subtracting(have).sorted(), [])
    check("в каталоге нет состояний без случая в типе",
          have.subtracting(want).sorted(), [])

    check("идентификаторы уникальны", ids.count, have.count)
    check("каталог не пуст", ids.isEmpty, false)

    // id — это имя PNG и имя фрейма Figma одновременно. Пробел или заглавная
    // в начале ломают замену картинок при переснятии.
    let shape = ids.filter { id in
        let parts = id.split(separator: "-")
        guard parts.count == 2, let head = parts.first, let tail = parts.last else { return true }
        return !(head.allSatisfy { $0.isLowercase }
                 && tail.first?.isLowercase == true
                 && tail.allSatisfy { $0.isLetter || $0.isNumber })
    }
    check("идентификаторы вида «экран-состояние»", shape.sorted(), [])

    check("у каждого состояния назван экран",
          UIStateCatalog.all.filter { $0.screen.isEmpty }.map(\.id), [])
    check("у каждого состояния есть описание",
          UIStateCatalog.all.filter { $0.what.isEmpty }.map(\.id), [])

    // Нода макета либо есть в виде «12345:678», либо честно отсутствует.
    let badNode = UIStateCatalog.all.compactMap { entry -> String? in
        guard let node = entry.node else { return nil }
        let parts = node.split(separator: ":")
        let valid = parts.count == 2 && parts.allSatisfy { $0.allSatisfy(\.isNumber) }
        return valid ? nil : entry.id
    }
    check("ноды записаны как «12345:678»", badNode.sorted(), [])

    // Сообщения ошибок поля не должны совпадать: одинаковый текст у двух
    // случаев означает, что один из них на экране неотличим от другого.
    let messages = FieldError.allCases.map(\.message)
    check("у каждой ошибки поля свой текст", messages.count, Set(messages).count)
}

// MARK: - ServiceMath: светофор срочности и текст напоминания

do {
    check("зелёный, пока далеко", ServiceMath.urgency(kmLeft: 9_000), .normal)
    check("жёлтый ровно на пороге", ServiceMath.urgency(kmLeft: 5_000), .soon)
    check("жёлтый ближе к порогу", ServiceMath.urgency(kmLeft: 1_000), .soon)
    check("красный за 1000", ServiceMath.urgency(kmLeft: 999), .urgent)
    check("просроченное — красное", ServiceMath.urgency(kmLeft: 0), .urgent)

    check("карточка ТО: сумма и пробег в первой строке",
          ServiceMath.cardHeadline(amount: 12_000, mileage: 205_000),
          "12\u{00A0}000\u{00A0}₽ · 205\u{00A0}000\u{00A0}км")
    check("карточка ТО: работы через запятую",
          ServiceMath.cardSubtitle(works: ["Замена масла", " Фильтр "]), "Замена масла, Фильтр")
    check("карточка ТО без работ так и говорит",
          ServiceMath.cardSubtitle(works: []), "Работы не\u{00A0}записаны")
    check("работа без названия — тоже «без работ»",
          ServiceMath.cardSubtitle(works: ["  "]), "Работы не\u{00A0}записаны")

    check("напоминание с номером",
          ServiceMath.reminderText(name: "Лада Веста", plate: "В 777 ОР 777",
                                   kmLeft: 1_000),
          "Лада Веста В 777 ОР 777 — ТО через 1\u{00A0}000\u{00A0}км")
    check("напоминание без номера",
          ServiceMath.reminderText(name: "Моя машина", plate: "", kmLeft: 800),
          "Моя машина — ТО через 800\u{00A0}км")
    check("напоминание на нуле — без «через 0 км»",
          ServiceMath.reminderText(name: "Моя машина", plate: "", kmLeft: 0),
          "Моя машина — пробег до\u{00A0}ТО вышел")
}

// MARK: - CarCatalog: название машины → слаг кадра каталога

do {
    // Русские и латинские написания, бренд-гейт, поколения по году.
    check("Веста по-русски", CarCatalog.slug(name: "Лада Веста"), "lada-vesta")
    check("Веста SW Cross", CarCatalog.slug(name: "LADA VESTA SW CROSS"), "lada-vesta-sw")
    check("ВАЗ-21074 — классика", CarCatalog.slug(name: "ВАЗ-21074"), "lada-2107")
    check("Нива без уточнения — Legend",
          CarCatalog.slug(name: "Lada Niva"), "lada-niva-legend")
    check("Нива Шевроле — не Лада",
          CarCatalog.slug(name: "Chevrolet Niva"), "chevrolet-niva")
    check("Rio нового поколения по году",
          CarCatalog.slug(name: "Kia Rio", generation: "IV (2017-2022)"), "kia-rio-4")
    check("Rio старого поколения по году",
          CarCatalog.slug(name: "Kia Rio", generation: "III (2011-2016)"), "kia-rio-3")
    check("Rio без поколения — новейшее", CarCatalog.slug(name: "Киа Рио"), "kia-rio-4")
    check("Camry по году поколения",
          CarCatalog.slug(name: "Toyota Camry", generation: "XV50 (2011-2017)"),
          "toyota-camry-50")
    check("BMW серии по префиксу", CarCatalog.slug(name: "BMW 320d"), "bmw-3-g20")
    check("X5 раньше серий", CarCatalog.slug(name: "BMW X5 30d"), "bmw-x5")
    check("Mazda 3 не ловит CX-5", CarCatalog.slug(name: "Mazda CX-5"), "mazda-cx5")
    check("бренд без модели — nil", CarCatalog.slug(name: "Kia Mohave"), nil)
    check("GL-Class — свой кадр, а не «class» → C",
          CarCatalog.slug(name: "Mercedes-Benz GL-Class"), "mercedes-gl")
    check("C-класс матчится по индексу",
          CarCatalog.slug(name: "Mercedes-Benz C180"), "mercedes-c-w205")
    check("незнакомый бренд — nil", CarCatalog.slug(name: "Saturn Ion"), nil)
    check("Zeekr 001", CarCatalog.slug(name: "Zeekr 001"), "zeekr-001")
    check("ВАЗ 2112 — хэтчбек", CarCatalog.slug(name: "ВАЗ-2112"), "lada-2112")
    check("ВАЗ 2115 — седан", CarCatalog.slug(name: "ВАЗ-2115"), "lada-2115")
    check("ВАЗ 2114 — хэтчбек", CarCatalog.slug(name: "ВАЗ-2114"), "lada-2114")
    check("Belgee X50+", CarCatalog.slug(name: "Belgee X50+"), "belgee-x50-plus")
    check("Belgee X50", CarCatalog.slug(name: "Belgee X50"), "belgee-x50")
    check("Tenet T4L", CarCatalog.slug(name: "Тенет Т4Л"), "tenet-t4l")
    check("Corolla Cross", CarCatalog.slug(name: "Toyota Corolla Cross"), "toyota-corolla-cross")
    check("Mazda CX-30", CarCatalog.slug(name: "Mazda CX-30"), "mazda-cx30")
    check("Land Cruiser 300 по кузову",
          CarCatalog.slug(name: "Toyota Land Cruiser", generation: "J300 (2021-2026)"),
          "toyota-lc300")
    check("Land Cruiser Prado", CarCatalog.slug(name: "Toyota Land Cruiser Prado"), "toyota-lc-prado")
    check("Octavia A8 по кузову",
          CarCatalog.slug(name: "Skoda Octavia", generation: "A8 (2020-2026)"), "skoda-octavia-a8")
    check("Octavia A7 по году",
          CarCatalog.slug(name: "Skoda Octavia", generation: "2018"), "skoda-octavia-a7")
    check("модель чужого бренда не матчится",
          CarCatalog.slug(name: "Москвич Веста"), nil)
    check("пасхалка по номеру важнее модели",
          CarCatalog.slug(name: "Land Rover Discovery 3",
                          plate: "Н 600 НА 190"), "giraffe-discovery")
    check("чужой номер пасхалку не трогает",
          CarCatalog.slug(name: "Лада Веста", plate: "В 777 ОР 777"),
          "lada-vesta")
    check("год из строки поколения", CarCatalog.firstYear("X166 (2015-2026)"), 2015)
    check("год не находится в мусоре", CarCatalog.firstYear("седан 12345"), nil)

    // Вторая очередь каталога (2026-09-15): третьи поколения и новые марки.
    // Граница поколений — год старта нового, как у Rio и Focus.
    check("Camry XV40 по году",
          CarCatalog.slug(name: "Toyota Camry", generation: "XV40 (2006-2011)"),
          "toyota-camry-40")
    check("Camry 2011 — уже XV50",
          CarCatalog.slug(name: "Toyota Camry", generation: "XV50 (2011-2017)"),
          "toyota-camry-50")
    check("Camry с индексом кузова — индекс сильнее года",
          CarCatalog.slug(name: "Toyota Camry XV40", generation: "(2015-2017)"),
          "toyota-camry-40")
    check("E-класс до 2009 — W211",
          CarCatalog.slug(name: "Mercedes-Benz E 240", generation: "W211 (2002-2009)"),
          "mercedes-e-w211")
    check("E-класс без года — новейший W212",
          CarCatalog.slug(name: "Mercedes-Benz E200"), "mercedes-e-w212")
    check("C-класс 2011 — W204",
          CarCatalog.slug(name: "Mercedes-Benz C180", generation: "W204 (2007-2014)"),
          "mercedes-c-w204")
    check("C180 без года — по-прежнему W205",
          CarCatalog.slug(name: "Mercedes-Benz C180"), "mercedes-c-w205")
    check("ML — не GL",
          CarCatalog.slug(name: "Mercedes-Benz ML 350"), "mercedes-ml")
    check("BMW 320d 2008 — E90",
          CarCatalog.slug(name: "BMW 320d", generation: "E90 (2005-2012)"), "bmw-3-e90")
    check("BMW 320d без года — новейшая G20",
          CarCatalog.slug(name: "BMW 320d"), "bmw-3-g20")
    check("BMW 525 с индексом E60 — E60 при любом годе",
          CarCatalog.slug(name: "BMW 525i E60", generation: "(2015-2017)"), "bmw-5-e60")
    check("X3 раньше серий", CarCatalog.slug(name: "BMW X3 xDrive20d"), "bmw-x3-g01")
    check("Pajero Sport — не большой Pajero",
          CarCatalog.slug(name: "Mitsubishi Pajero Sport"), "mitsubishi-pajero-sport")
    check("Pajero без Sport — четвёртый",
          CarCatalog.slug(name: "Митсубиси Паджеро"), "mitsubishi-pajero-4")
    check("Tiggo 4 Pro", CarCatalog.slug(name: "Chery Tiggo 4 Pro"), "chery-tiggo4")
    check("Tiggo 8 Pro Max", CarCatalog.slug(name: "Chery Tiggo 8 Pro Max"), "chery-tiggo8")
    check("Хёндэ Акцент по-русски", CarCatalog.slug(name: "Хендай Акцент"), "hyundai-accent")
    check("ВАЗ-21099 — девятка", CarCatalog.slug(name: "ВАЗ 21099"), "lada-2109")
    check("Москвич 3 — свой кадр", CarCatalog.slug(name: "Москвич 3"), "moskvich-3")
    check("Omoda S5 — не C5", CarCatalog.slug(name: "Omoda S5"), "omoda-s5")
    check("Omoda C5 кириллицей — по-прежнему C5",
          CarCatalog.slug(name: "Омода С5"), "omoda-c5")
}

// ---------------------------------------------------------------- PhoneFormat

group("PhoneFormat") {
    check("номер Яндекса разбирается в tel:",
          PhoneFormat.dial("+7 (495) 123-45-67"), "tel:+74951234567")
    check("восьмёрка без плюса остаётся без плюса",
          PhoneFormat.dial("8 800 555-35-35"), "tel:88005553535")
    check("плюс внутри номера не доезжает до ссылки",
          PhoneFormat.dial("8 (800) 555+35+35"), "tel:88005553535")
    check("короткий номер сервиса проходит", PhoneFormat.dial("0890"), "tel:0890")
    check("текст вместо номера — nil", PhoneFormat.dial("звоните в приёмку"), nil)
    check("трёх цифр мало", PhoneFormat.dial("123"), nil)
    check("шестнадцати цифр много",
          PhoneFormat.dial("+1234567890123456"), nil)
    check("пустая строка — nil", PhoneFormat.dial("   "), nil)

    check("первым берётся первый разобранный номер",
          PhoneFormat.first(of: ["добавочный 12", "+7 495 123-45-67"]),
          "+7 495 123-45-67")
    check("порядок Яндекса сохраняется",
          PhoneFormat.first(of: ["+7 495 111-11-11", "+7 495 222-22-22"]),
          "+7 495 111-11-11")
    check("списка нет — номера нет", PhoneFormat.first(of: []), nil)

    check("подпись склеивается неразрывными пробелами",
          PhoneFormat.display("+7 (495) 123-45-67"),
          "+7\u{00A0}(495)\u{00A0}123-45-67")
    check("лишние пробелы по краям уходят",
          PhoneFormat.display("  8 800 555-35-35 "),
          "8\u{00A0}800\u{00A0}555-35-35")
}

// --------------------------------------------------------------- FindingsEmpty

group("FindingsEmpty: пустое состояние шторки находок") {
    let all: [FindingsEmpty] = [.nothingFound, .unsure,
                                .notEngine(explanation: "В записи почти тишина."),
                                .failed(reason: "Сервер диагностики недоступен")]
    check("у каждого состояния есть заголовок, текст и значок",
          all.filter { $0.title.isEmpty || $0.message.isEmpty || $0.symbol.isEmpty }.count, 0)
    check("заголовки разные", Set(all.map(\.title)).count, all.count)
    check("«порадуйтесь» — только когда разбор сказал «норма»",
          all.filter { $0.message.contains("порадуйтесь") }, [.nothingFound])
    check("галочка — только у «нормы»",
          all.filter { $0.symbol.contains("checkmark") }, [.nothingFound])
    check("мотора не слышно — текст привратника как есть",
          FindingsEmpty.notEngine(explanation: "В записи почти тишина.").message,
          "В записи почти тишина.")
    check("сбой называет причину",
          FindingsEmpty.failed(reason: "Сервер диагностики недоступен").message
              .hasPrefix("Сервер диагностики недоступен. "), true)
}

// ------------------------------------------ Что показывает шторка по разбору

group("FindingsEmpty.of: ответ разбора → пусто или находки") {
    let heard = "В записи почти тишина."
    func of(_ model: Bool, _ engine: Bool, _ verdict: String) -> FindingsEmpty? {
        FindingsEmpty.of(modelLoaded: model, isEngine: engine, verdict: verdict,
                         heardExplanation: heard)
    }
    check("неисправность — находки, не пустое состояние", of(true, true, "fault"), nil)
    check("норма — «ничего не нашли»", of(true, true, "normal"), .nothingFound)
    check("вердикт посередине — «судить не берёмся»", of(true, true, "uncertain"), .unsure)
    check("незнакомый вердикт — тоже «не берёмся», а не находки", of(true, true, "???"), .unsure)
    check("не мотор — текст привратника", of(true, false, "fault"),
          .notEngine(explanation: heard))
    check("не мотор старше вердикта «норма»", of(true, false, "normal"),
          .notEngine(explanation: heard))
    check("без модели — сбой, что бы ни пришло дальше", of(false, true, "fault"),
          .failed(reason: "Сервер запущен без модели"))

    // Главное свойство: находки возможны ровно в одном сочетании из всех.
    var withFindings = 0
    for model in [true, false] { for engine in [true, false] {
        for verdict in ["fault", "normal", "uncertain", ""] where of(model, engine, verdict) == nil {
            withFindings += 1
        }
    } }
    check("находки показываются в одном сочетании из шестнадцати", withFindings, 1)
}

// ------------------------------------------------ Словарь разбора и обратно

group("DiagnosisVocabulary: код ↔ название") {
    let codes = DiagnosisVocabulary.partCodes
    check("у каждого кода есть русское название",
          codes.filter { DiagnosisVocabulary.part($0) == $0 }, [])
    check("у каждого кода есть зона",
          codes.filter { DiagnosisVocabulary.zone(forPart: $0) == "Не определено" }, [])
    check("коды не повторяются", Set(codes).count, codes.count)
    check("название находит свой код у каждой детали",
          codes.filter { DiagnosisVocabulary.partCode(forTitle: DiagnosisVocabulary.part($0)) != $0 }, [])
    // Старые находки без кода должны получить объяснение или расходники —
    // ради этого обратный поиск и заведён.
    check("у найденной по названию детали есть что показать",
          codes.filter { PartAdvice.meaning($0) == nil && PartAdvice.parts($0).isEmpty }, [])
    check("два кода с одним названием ведут в первый",
          DiagnosisVocabulary.partCode(forTitle: DiagnosisVocabulary.part("bad_wheal_bearing")),
          "wheel_bearing")
    check("лишние пробелы не мешают",
          DiagnosisVocabulary.partCode(forTitle: " Генератор "), "alternator")
    check("незнакомое название — nil, а не догадка",
          DiagnosisVocabulary.partCode(forTitle: "Ничего тревожного не слышно"), nil)
    check("карточка вердикта деталью не считается",
          DiagnosisVocabulary.partCode(forTitle: "Похоже на неисправность"), nil)
    let stub = [(title: "Проблемы с трансмиссией", code: "transmission")]
    check("название заглушки находится через extra",
          DiagnosisVocabulary.partCode(forTitle: "Проблемы с трансмиссией", extra: stub),
          "transmission")
    check("словарь старше extra",
          DiagnosisVocabulary.partCode(forTitle: "Генератор",
                                       extra: [(title: "Генератор", code: "belt")]),
          "alternator")
}

// ------------------------------------------- Дата сохранённого прослушивания

group("ListeningSummary.savedDate") {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Moscow")!
    func day(_ y: Int, _ m: Int, _ d: Int) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: 12))!
    }
    let now = day(2026, 10, 6)
    check("тот же год — без года",
          ListeningSummary.savedDate(day(2026, 9, 26), now: now, calendar: calendar), "26 сентября")
    check("прошлый год — с годом, и год не отрывается",
          ListeningSummary.savedDate(day(2025, 12, 31), now: now, calendar: calendar),
          "31 декабря\u{00A0}2025")
    check("1 января текущего года — без года",
          ListeningSummary.savedDate(day(2026, 1, 1), now: now, calendar: calendar), "1 января")
}

// ------------------------------------------------------- Поиск расходника

group("PartAdvice.searchURL: «Найти» из шторки") {
    let url = PartAdvice.searchURL(item: "Масло трансмиссионное", carName: "Mercedes-Benz GL-класс")
    check("поиск идёт в Яндекс Маркет", url?.host, "market.yandex.ru")
    let text = url.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) }?
        .queryItems?.first { $0.name == "text" }?.value
    check("в запросе расходник и машина", text, "Масло трансмиссионное Mercedes-Benz GL-класс")
    let alone = PartAdvice.searchURL(item: "Фильтр\u{00A0}АКПП", carName: nil)
        .flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) }?
        .queryItems?.first { $0.name == "text" }?.value
    check("без машины — только расходник, неразрывный пробел снят", alone, "Фильтр АКПП")
}

// --------------------------------------------------------------- PlaceDetails

group("PlaceDetails: фото и рейтинг карточки места") {
    let photo = "https://avatars.mds.yandex.net/get-altay/4344240/2a00/%s"
    check("размер встаёт на место %s",
          PlaceDetails(photo: photo).photoURL(.large)?.absoluteString,
          "https://avatars.mds.yandex.net/get-altay/4344240/2a00/XL")
    check("нет шаблона — нет адреса", PlaceDetails().photoURL(.large), nil)
    check("без места под размер — нет адреса",
          PlaceDetails(photo: "https://avatars.mds.yandex.net/x").photoURL(.large), nil)
    check("не https — нет адреса",
          PlaceDetails(photo: "http://avatars.mds.yandex.net/%s").photoURL(.large), nil)
    check("оценка с запятой", PlaceDetails(rating: 4.9, ratings: 827).ratingLabel, "4,9")
    check("ровная оценка — с нулём", PlaceDetails(rating: 4, ratings: 17).ratingLabel, "4,0")
    check("округление до десятых", PlaceDetails(rating: 4.96, ratings: 3).ratingLabel, "5,0")
    check("никто не оценивал — подписи нет", PlaceDetails(rating: 0, ratings: 0).ratingLabel, nil)
    check("оценки нет вовсе", PlaceDetails().ratingLabel, nil)
}

// ----------------------------------------------------------- BusinessContacts

group("BusinessContacts") {
    check("t.me — Telegram, даже с тегом social",
          BusinessContacts.link(href: "https://t.me/servis", tag: "social")?.channel, .telegram)
    check("поддомен WhatsApp узнаётся",
          BusinessContacts.link(href: "https://api.whatsapp.com/send?phone=7", tag: "social")?.channel,
          .whatsapp)
    check("мобильный ВКонтакте узнаётся",
          BusinessContacts.link(href: "https://m.vk.com/servis", tag: nil)?.channel, .vk)
    check("чужой домен с похожим хвостом — не ВКонтакте",
          BusinessContacts.link(href: "https://notvk.com/x", tag: "social"), nil)
    check("схема viber открывает приложение",
          BusinessContacts.link(href: "viber://chat?number=79991234567", tag: nil)?.channel, .viber)
    check("self — сайт", BusinessContacts.link(href: "https://servis.ru", tag: "self")?.channel,
          .website)
    check("booking — онлайн-запись",
          BusinessContacts.link(href: "https://n123.yclients.com", tag: "booking")?.channel, .booking)
    check("атрибуция не показывается",
          BusinessContacts.link(href: "https://yandex.ru/maps/org/1", tag: "attribution"), nil)
    check("адресу без схемы дописывается https",
          BusinessContacts.link(href: "www.servis.ru", tag: "self")?.url.absoluteString,
          "https://www.servis.ru")
    check("javascript: не открываем",
          BusinessContacts.link(href: "javascript:alert(1)", tag: "self"), nil)

    let links = BusinessContacts.links(from: [
        (href: "https://servis.ru", tag: "self"),
        (href: "https://t.me/first", tag: "social"),
        (href: "https://t.me/second", tag: "social"),
        (href: "https://instagram.com/servis", tag: "social"),
        (href: "https://n1.yclients.com", tag: "booking")
    ])
    check("по одной ссылке на канал, в порядке кнопок",
          links.map(\.channel), [.booking, .telegram, .website])
    check("первая ссылка канала побеждает",
          links.first { $0.channel == .telegram }?.url.absoluteString, "https://t.me/first")
}

// ------------------------------------------------------------ Запись на сервис

group("Запись на сервис") {
    check("зелёная зона — рано", ServiceMath.suggestsBooking(kmLeft: 5_001), false)
    check("жёлтая с первого километра", ServiceMath.suggestsBooking(kmLeft: 5_000), true)
    check("красная — тем более", ServiceMath.suggestsBooking(kmLeft: 0), true)
    check("в зелёной подписи нет", ServiceMath.bookingHint(kmLeft: 7_000), nil)
    check("жёлтая называет свой порог", ServiceMath.bookingHint(kmLeft: 3_200),
          "Осталось меньше 5\u{00A0}000\u{00A0}км")
    check("красная — свой", ServiceMath.bookingHint(kmLeft: 400),
          "Осталось меньше 1\u{00A0}000\u{00A0}км")
    check("просрочено — без числа", ServiceMath.bookingHint(kmLeft: 0), "Самое время пройти ТО")

    let here = GeoPoint(latitude: 55.75, longitude: 37.61)
    check("ближайшая по расстоянию, а не первая в выдаче",
          MapGeo.nearest(to: here, among: [GeoPoint(latitude: 55.80, longitude: 37.61),
                                           GeoPoint(latitude: 55.751, longitude: 37.61)]), 1)
    check("точек нет — ближайшей нет", MapGeo.nearest(to: here, among: []), nil)
}

// ---------------------------------------------------------- ListeningSummary

group("ListeningSummary") {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "Europe/Moscow")!
    let noon = cal.date(from: DateComponents(year: 2026, month: 9, day: 25, hour: 12))!
    let lateYesterday = cal.date(from: DateComponents(year: 2026, month: 9, day: 24, hour: 23))!
    let twelfth = cal.date(from: DateComponents(year: 2026, month: 9, day: 12, hour: 9))!

    check("вчера вечером — это вчера, а не сегодня",
          ListeningSummary.daysSince(lateYesterday, now: noon, calendar: cal), 1)
    check("12-е против 25-го — 13 дней", ListeningSummary.daysSince(twelfth, now: noon, calendar: cal), 13)
    check("будущая дата не даёт минуса", ListeningSummary.daysSince(noon, now: twelfth, calendar: cal), 0)

    check("две недели — ещё свежее", ListeningSummary.isStale(days: 14), false)
    check("пятнадцать дней — устарело", ListeningSummary.isStale(days: 15), true)

    check("сегодня", ListeningSummary.title(days: 0), "Слушали сегодня")
    check("вчера", ListeningSummary.title(days: 1), "Слушали вчера")
    check("3 дня", ListeningSummary.title(days: 3), "Слушали 3\u{00A0}дня назад")
    check("11 дней", ListeningSummary.title(days: 11), "Слушали 11\u{00A0}дней назад")
    check("21 день", ListeningSummary.title(days: 21), "Слушали 21\u{00A0}день назад")
    check("не слушали", ListeningSummary.title(days: nil), "Мотор ещё не слушали")

    check("дата по-русски в родительном", ListeningSummary.dayMonth(twelfth, calendar: cal), "12 сентября")

    check("проехали после ТО",
          ListeningSummary.kmAfterService(checkMileage: 56_400, lastServiceMileage: 50_000), 6_400)
    check("пробег прослушивания меньше ТО — не считаем",
          ListeningSummary.kmAfterService(checkMileage: 49_000, lastServiceMileage: 50_000), nil)

    check("находка в середине фразы — со строчной",
          ListeningSummary.inSentence("Ремень привода"), "ремень привода")
    check("аббревиатура остаётся", ListeningSummary.inSentence("ДВС троит"), "ДВС троит")

    let full = ListeningSummary.message(
        carName: "Kia Rio", plate: "В 777 ОР 777", odometer: 56_800,
        lastService: .init(date: "25 июня", mileage: 50_000),
        check: .init(date: "12 сентября", mileage: 56_400,
                     findings: ["Ремень привода", "Подшипник генератора"]))
    check("сводка для сервиса целиком", full, """
    Здравствуйте! Хочу записаться на ТО.
    Kia Rio, В 777 ОР 777, пробег 56\u{00A0}800\u{00A0}км.
    Последнее ТО — 25 июня, на 50\u{00A0}000\u{00A0}км.
    Beepy слушал мотор 12 сентября на 56\u{00A0}400\u{00A0}км — похоже на: ремень привода, подшипник генератора.
    """)
    let bare = ListeningSummary.message(carName: "Lada Vesta", plate: "", odometer: 12_000,
                                        lastService: nil, check: nil)
    check("без номера, ТО и прослушивания — только машина и пробег", bare, """
    Здравствуйте! Хочу записаться на ТО.
    Lada Vesta, пробег 12\u{00A0}000\u{00A0}км.
    """)
    check("чистое прослушивание так и называется",
          ListeningSummary.message(carName: "Kia Rio", plate: "", odometer: 1, lastService: nil,
                                   check: .init(date: "1 октября", mileage: nil, findings: []))
            .hasSuffix("Beepy слушал мотор 1 октября — явных неисправностей не нашёл."), true)
}

// ------------------------------------------------------ MapGeo: шторка мест

group("MapGeo: поиск по списку и дубли") {
    check("пустой запрос подходит всему", MapGeo.matches(query: "  ", title: "Гараж", subtitle: nil), true)
    check("слово из адреса", MapGeo.matches(query: "остоженка", title: "Гараж 77", subtitle: "Остоженка, 25"), true)
    check("все слова обязательны", MapGeo.matches(query: "гараж садовая", title: "Гараж 77", subtitle: "Остоженка, 25"), false)
    check("ё и регистр", MapGeo.matches(query: "ТЁПЛЫЙ", title: "Теплый стан", subtitle: nil), true)
    check("ключ дубля без регистра и лишних пробелов",
          MapGeo.duplicateKey(title: "Фсервис ", subtitle: "Турчанинов  пер., 6"),
          MapGeo.duplicateKey(title: "ФСЕРВИС", subtitle: "турчанинов пер., 6"))
    check("тот же адрес, другое название — разные места",
          MapGeo.duplicateKey(title: "Гараж", subtitle: "Крымский Вал, 9")
              == MapGeo.duplicateKey(title: "Гараж 77", subtitle: "Крымский Вал, 9"), false)
    check("остаётся первое из одинаковых, порядок цел",
          MapGeo.unique(["б", "а", "Б", "в", "а"]) { $0.lowercased() }, ["б", "а", "в"])
}

// ---------------------------------------------------------------- PartAdvice

group("PartAdvice: что это может быть и что купить") {
    // У каждой детали, для которой есть что купить, есть и объяснение:
    // иначе в шторке находка выйдет без второй строки.
    let parts = ["engine_internal", "rod_knock", "valvetrain", "low_oil", "fuel_ignition",
                 "fuel_pump", "belt", "alternator", "water_pump", "ac_compressor", "exhaust",
                 "turbo", "cv_joint", "cv_axle", "differential", "suspension", "mounts",
                 "power_steering", "brakes", "wheel_bearing", "bad_wheal_bearing",
                 "wheel_tire", "tires", "transmission", "cooling_other"]
    check("объяснение есть у всех деталей с расходниками",
          parts.filter { !PartAdvice.parts($0).isEmpty && PartAdvice.meaning($0) == nil }, [])
    check("неизвестная деталь — без объяснения", PartAdvice.meaning("none"), nil)
    check("масло — капля", PartAdvice.symbol(forItem: "Масло моторное"), "drop.fill")
    check("фильтр раньше масла не ловится", PartAdvice.symbol(forItem: "Масляный фильтр"),
          "line.3.horizontal.decrease")
    check("незнакомое — гаечный ключ", PartAdvice.symbol(forItem: "Что-то"), "wrench.and.screwdriver.fill")
    check("поиск с машиной",
          PartAdvice.searchURL(item: "Ступица в\u{00A0}сборе", carName: "Kia Rio")?.absoluteString,
          "https://market.yandex.ru/search?text=%D0%A1%D1%82%D1%83%D0%BF%D0%B8%D1%86%D0%B0%20%D0%B2%20%D1%81%D0%B1%D0%BE%D1%80%D0%B5%20Kia%20Rio")
    check("поиск без машины — только деталь",
          PartAdvice.searchURL(item: "Помпа", carName: nil)?.absoluteString,
          "https://market.yandex.ru/search?text=%D0%9F%D0%BE%D0%BC%D0%BF%D0%B0")
    check("пустое название машины не даёт хвостового пробела",
          PartAdvice.searchURL(item: "Помпа", carName: "  ")?.absoluteString,
          "https://market.yandex.ru/search?text=%D0%9F%D0%BE%D0%BC%D0%BF%D0%B0")
}

// ------------------------------------------------------------- Лента фото

group("PlaceDetails.photoURLs: лента фото") {
    let a = "https://avatars.mds.yandex.net/get-altay/1/a/%s"
    let b = "https://avatars.mds.yandex.net/get-altay/1/b/%s"
    let details = PlaceDetails(photo: a, photos: [a, b, a, "http://x/%s", "https://x/без-размера"])
    check("лента: повторы и негодные адреса выпадают",
          details.photoURLs(.large).map(\.absoluteString),
          ["https://avatars.mds.yandex.net/get-altay/1/a/XL", "https://avatars.mds.yandex.net/get-altay/1/b/XL"])
    check("лента: не больше предела", details.photoURLs(.large, limit: 1).count, 1)
    check("лента: без фото пусто", PlaceDetails().photoURLs(.large).isEmpty, true)
}

// ------------------------------------------------- Карта без геопозиции

group("MapGeo.fallbackCenter: куда смотреть без геопозиции") {
    check("без мест — Москва", MapGeo.fallbackCenter(saved: []), MapGeo.moscow)
    let one = GeoPoint(latitude: 59.93, longitude: 30.31)
    check("одно место — оно само", MapGeo.fallbackCenter(saved: [one]), one)
    let middle = MapGeo.fallbackCenter(saved: [GeoPoint(latitude: 10, longitude: 20),
                                                GeoPoint(latitude: 30, longitude: 40)])
    check("два места — середина", middle, GeoPoint(latitude: 20, longitude: 30))
}

// ---------------------------------------------------------------- TripMath

group("TripMath: автопробег") {
    func sample(_ lat: Double, _ lon: Double, acc: Double = 5, t: Double) -> TripMath.Sample {
        TripMath.Sample(latitude: lat, longitude: lon, accuracy: acc, time: t)
    }
    let a = sample(55.7400, 37.6000, t: 0)
    // 0.001° широты — 111,2 м.
    let b = sample(55.7410, 37.6000, t: 10)

    check("первый годный отсчёт — опора", TripMath.step(from: nil, to: a), .anchor)
    check("грубый отсчёт пропускается", TripMath.step(from: a, to: sample(55.75, 37.6, acc: 80, t: 10)), .skip)
    check("негодный отсчёт пропускается", TripMath.step(from: nil, to: sample(55.74, 37.6, acc: -1, t: 0)), .skip)
    check("дрожь на месте пропускается", TripMath.step(from: a, to: sample(55.74003, 37.6, t: 5)), .skip)
    check("скачок быстрее 252 км/ч пропускается", TripMath.step(from: a, to: sample(55.75, 37.6, t: 5)), .skip)
    check("время назад пропускается", TripMath.step(from: b, to: a), .skip)
    if case .move(let meters) = TripMath.step(from: a, to: b) {
        check("0,001° широты — 111 м", Int(meters.rounded()), 111)
    } else {
        check("обычный шаг считается", false, true)
    }

    // Десять шагов по 111 м с дрожью и скачком посередине.
    var track = (0...10).map { sample(55.74 + Double($0) * 0.001, 37.6, t: Double($0) * 10) }
    track.insert(sample(55.7451, 37.9, t: 51), at: 6)
    track.insert(sample(55.74502, 37.6, t: 52), at: 7)
    // Путь по всем отсчётам подряд — так их кормит `TripTracker`.
    func total(_ samples: [TripMath.Sample]) -> Double {
        var progress = TripMath.Progress()
        samples.forEach { progress.add($0) }
        return progress.meters
    }
    check("путь по треку: 1 112 м, шум не добавил", Int(total(track).rounded()), 1112)
    check("пустой трек — ноль", total([]), 0)

    // После скачка опора прежняя: следующий честный отсчёт меряется от неё.
    var progress = TripMath.Progress()
    [a, sample(55.80, 37.6, t: 1), b].forEach { progress.add($0) }
    check("скачок не сдвигает опору", Int(progress.meters.rounded()), 111)

    check("хвост меньше километра переносится", TripMath.settle(meters: 900, carry: 0).km, 0)
    check("перенос копится", TripMath.settle(meters: 900, carry: 900).km, 1)
    check("остаток после километра", Int(TripMath.settle(meters: 900, carry: 900).carry.rounded()), 800)
    check("12,4 км — 12 в пробег", TripMath.settle(meters: 12_400, carry: 0).km, 12)
    check("отрицательный путь — ноль", TripMath.settle(meters: -5, carry: -5).km, 0)

    check("поездка стоит — «0 м», а не «10 м»", TripMath.liveDistance(0), "0\u{00A0}м")
    check("поездка едет — обычная подпись", TripMath.liveDistance(1_240), "1,2\u{00A0}км")

    check("поездка в 13 часов — забытая", TripMath.isStale(startedAt: 0, now: 13 * 3600), true)
    check("поездка в 3 часа — нет", TripMath.isStale(startedAt: 0, now: 3 * 3600), false)

    check("пробег без поездок — без «≈»", TripMath.odometerLabel(56_412, trackedKm: 0), "56\u{00A0}412\u{00A0}км")
    check("пробег с поездками — с «≈»", TripMath.odometerLabel(56_412, trackedKm: 30), "≈\u{00A0}56\u{00A0}412\u{00A0}км")

    check("команда запускает подсчёт только с «Всегда»",
          [TripAccess.notAsked, .whenInUse, .always, .denied].map(\.worksFromCommand),
          [false, false, true, false])
    check("подписи доступа короткие и разные",
          Set([TripAccess.notAsked, .whenInUse, .always, .denied].map(\.status)).count, 4)
}

group("TripTrack.project: путь без карты") {
    let a = GeoPoint(latitude: 55.7400, longitude: 37.6000)
    let b = GeoPoint(latitude: 55.7500, longitude: 37.6000)   // строго на север
    let c = GeoPoint(latitude: 55.7400, longitude: 37.6200)   // строго на восток
    let northward = TripTrack.project([a, b], width: 300, height: 150, inset: 20)
    check("две точки на север: одна над другой, по центру",
          northward.map { $0.x.rounded() }, [150, 150])
    check("север вверху", northward.map { $0.y.rounded() }, [130, 20])
    let eastward = TripTrack.project([a, c], width: 300, height: 150, inset: 20)
    check("две точки на восток: слева направо, по середине высоты",
          eastward.map { [$0.x.rounded(), $0.y.rounded()] }, [[20, 75], [280, 75]])
    let corner = TripTrack.project([a, b, c], width: 300, height: 150, inset: 20)
    check("ничего не выходит за поле",
          corner.allSatisfy { $0.x >= 20 && $0.x <= 280 && $0.y >= 20 && $0.y <= 130 }, true)
    check("одна точка — в центре кадра",
          TripTrack.project([a, a], width: 300, height: 150, inset: 20),
          [TripTrack.Spot(x: 150, y: 75), TripTrack.Spot(x: 150, y: 75)])
    check("пустой маршрут — рисовать нечего",
          TripTrack.project([], width: 300, height: 150, inset: 20), [])
    check("кадр меньше полей — рисовать негде",
          TripTrack.project([a, b], width: 30, height: 30, inset: 20), [])
}

group("TripMath.forget: поездку удалили") {
    func parts(_ r: (km: Int, trackedKm: Int, carry: Double)) -> [Double] {
        [Double(r.km), Double(r.trackedKm), r.carry]
    }
    check("единственная поездка уходит целиком",
          parts(TripMath.forget(meters: 3903, trackedKm: 3, carry: 903)), [3, 0, 0])
    check("часть километра остаётся в переносе",
          parts(TripMath.forget(meters: 900, trackedKm: 2, carry: 100)), [1, 1, 200])
    check("поездка съела только перенос — пробег не меняется",
          parts(TripMath.forget(meters: 500, trackedKm: 2, carry: 700)), [0, 2, 200])
    check("после сверки с приборкой удаление пробег не трогает",
          parts(TripMath.forget(meters: 5000, trackedKm: 0, carry: 0)), [0, 0, 0])
    check("снимается не больше, чем поездки добавили",
          parts(TripMath.forget(meters: 9000, trackedKm: 3, carry: 0)), [3, 0, 0])
    let settled = TripMath.settle(meters: 3903, carry: 0)
    check("записали и удалили — пробег вернулся",
          TripMath.forget(meters: 3903, trackedKm: settled.km, carry: settled.carry).km, settled.km)
}

group("TripMath.adjust: расстояние поездки поправили") {
    func parts(_ r: (km: Int, trackedKm: Int, carry: Double)) -> [Double] {
        [Double(r.km), Double(r.trackedKm), r.carry]
    }
    check("прибавили — километры идут в пробег",
          parts(TripMath.adjust(from: 3_900, to: 6_000, trackedKm: 3, carry: 900)), [3, 6, 0])
    check("прибавили чуть-чуть — только перенос",
          parts(TripMath.adjust(from: 3_900, to: 4_000, trackedKm: 3, carry: 200)), [0, 3, 300])
    check("убавили — километры уходят из пробега",
          parts(TripMath.adjust(from: 6_000, to: 3_900, trackedKm: 6, carry: 0)), [-3, 3, 900])
    check("то же расстояние — ничего не меняется",
          parts(TripMath.adjust(from: 3_900, to: 3_900, trackedKm: 3, carry: 900)), [0, 3, 900])
    check("после сверки с приборкой прибавка идёт в пробег",
          parts(TripMath.adjust(from: 3_900, to: 5_900, trackedKm: 0, carry: 0)), [2, 2, 0])
    check("после сверки убавка пробег не трогает",
          parts(TripMath.adjust(from: 5_900, to: 3_900, trackedKm: 0, carry: 0)), [0, 0, 0])

    check("запятая", TripMath.meters(fromKm: "3,9"), 3_900)
    check("точка", TripMath.meters(fromKm: "3.9"), 3_900)
    check("целое с пробелом", TripMath.meters(fromKm: " 12 "), 12_000)
    check("разряды неразрывным пробелом", TripMath.meters(fromKm: "1\u{00A0}200"), 1_200_000)
    check("не число", TripMath.meters(fromKm: "три"), nil)
    check("пусто", TripMath.meters(fromKm: ""), nil)
    check("короче ста метров — не поездка", TripMath.meters(fromKm: "0,05"), nil)
    check("длиннее 2 000 км — опечатка", TripMath.meters(fromKm: "20000"), nil)
    check("в поле — с запятой", TripMath.kmField(3_903), "3,9")
    check("в поле — целое без дроби", TripMath.kmField(12_040), "12")
    check("поле разбирается обратно",
          TripMath.meters(fromKm: TripMath.kmField(2_792)), 2_800)
}

group("TripAuto: автоопределение поездки") {
    // 0.001° широты — 111,2 м.
    let home = GeoPoint(latitude: 55.7400, longitude: 37.6000)
    func north(_ meters: Double) -> GeoPoint {
        GeoPoint(latitude: 55.7400 + meters / 111_195, longitude: 37.6000)
    }
    func fix(_ meters: Double, acc: Double = 10, t: Double = 0) -> TripMath.Sample {
        let p = north(meters)
        return TripMath.Sample(latitude: p.latitude, longitude: p.longitude, accuracy: acc, time: t)
    }
    func motion(_ mode: TripAuto.Mode, sure: Bool = true) -> TripAuto.Motion {
        TripAuto.Motion(mode: mode, sure: sure)
    }

    check("в машине на светофоре — всё ещё машина",
          TripAuto.mode(automotive: true, cycling: false, walking: false, running: false,
                        stationary: true), .drive)
    check("бег — пешком",
          TripAuto.mode(automotive: false, cycling: false, walking: false, running: true,
                        stationary: false), .foot)
    check("велосипед отдельно",
          TripAuto.mode(automotive: false, cycling: true, walking: false, running: false,
                        stationary: false), .cycle)
    check("лежит",
          TripAuto.mode(automotive: false, cycling: false, walking: false, running: false,
                        stationary: true), .still)
    check("ни одного флага — неизвестно",
          TripAuto.mode(automotive: false, cycling: false, walking: false, running: false,
                        stationary: false), .unknown)

    // Память о местах.
    var memory = TripAuto.Memory()
    memory.park(at: home)
    check("первое место запомнено, телефон у машины",
          memory, TripAuto.Memory(spots: [home], atCar: true))
    memory.park(at: north(60))
    check("тот же двор — место заменяется, а не добавляется", memory.spots, [north(60)])
    memory.park(at: north(2_000))
    check("новое место встаёт первым", memory.spots, [north(2_000), north(60)])
    var crowded = TripAuto.Memory()
    for step in 0..<9 { crowded.park(at: north(Double(step) * 1_000)) }
    check("помним не больше шести мест", crowded.spots.count, TripAuto.maxSpots)
    check("самое старое место вытеснено", crowded.spots.last, north(3_000))

    var wrong = TripAuto.Memory(spots: [north(2_000), home], atCar: true)
    wrong.forget(at: north(2_030))
    check("поездку удалили — её конец больше не место стоянки",
          wrong, TripAuto.Memory(spots: [home], atCar: false))
    var untouched = TripAuto.Memory(spots: [home], atCar: true)
    untouched.forget(at: north(2_000))
    check("удалили поездку, кончившуюся не у места стоянки, — память та же",
          untouched, TripAuto.Memory(spots: [home], atCar: true))

    var seen = TripAuto.Memory(spots: [home], atCar: false)
    seen.seen(at: north(50), accuracy: 10, riding: false)
    check("замечен в зоне — у машины", seen.atCar, true)
    seen.seen(at: north(400), accuracy: 1_000, riding: false)
    check("грубый отсчёт ничего не меняет", seen.atCar, true)
    seen.seen(at: north(400), accuracy: 10, riding: true)
    check("уехал из зоны — это не «ушёл пешком»", seen.atCar, true)
    seen.seen(at: north(400), accuracy: 10, riding: false)
    check("замечен снаружи пешком — ушёл от машины", seen.atCar, false)

    // Слушать ли геопозицию после пробуждения.
    let away = TripAuto.Memory(spots: [home], atCar: false)
    let near = TripAuto.Memory(spots: [home], atCar: true)
    let empty = TripAuto.Memory()
    check("выход из зоны слушаем всегда",
          TripAuto.shouldProbe(away, origin: .zone, fix: nil, motion: motion(.foot)), true)
    check("мест ещё нет — первая поездка откуда угодно",
          TripAuto.shouldProbe(empty, origin: .wander, fix: fix(0), motion: nil), true)
    check("мест нет, но идёт пешком — не слушаем",
          TripAuto.shouldProbe(empty, origin: .wander, fix: fix(0), motion: motion(.foot)), false)
    check("неуверенное «идёт» не останавливает",
          TripAuto.shouldProbe(empty, origin: .wander, fix: fix(0),
                               motion: motion(.foot, sure: false)), true)
    check("ушёл от машины пешком — чужая поездка",
          TripAuto.shouldProbe(away, origin: .wander, fix: fix(1_000), motion: motion(.drive)), false)
    check("у машины и едет — выход из зоны опоздал, слушаем",
          TripAuto.shouldProbe(near, origin: .wander, fix: fix(50), motion: motion(.drive)), true)
    check("у машины, датчиков нет, точно вне зоны — слушаем",
          TripAuto.shouldProbe(near, origin: .wander, fix: fix(1_000, acc: 65), motion: nil), true)
    check("возможно, ещё в зоне — ждём выхода",
          TripAuto.shouldProbe(near, origin: .wander, fix: fix(100, acc: 65), motion: nil), false)
    check("грубый отсчёт задевает зону — ждём выхода",
          TripAuto.shouldProbe(near, origin: .wander, fix: fix(1_000, acc: 1_000), motion: nil), false)
    check("телефон лежит — не слушаем",
          TripAuto.shouldProbe(near, origin: .wander, fix: fix(1_000), motion: motion(.still)), false)
    check("отсчёта нет — слушаем",
          TripAuto.shouldProbe(near, origin: .wander, fix: nil, motion: nil), true)

    check("прошлая проба ничего не нашла — десять минут не слушаем",
          TripAuto.shouldProbe(near, origin: .wander, fix: fix(1_000, acc: 65), motion: nil,
                               sinceMiss: 300), false)
    check("через десять минут — слушаем снова",
          TripAuto.shouldProbe(near, origin: .wander, fix: fix(1_000, acc: 65), motion: nil,
                               sinceMiss: TripAuto.wanderCooldown), true)
    check("датчики: в машине — пауза не действует",
          TripAuto.shouldProbe(near, origin: .wander, fix: fix(1_000, acc: 65),
                               motion: motion(.drive), sinceMiss: 60), true)
    check("выход из зоны паузу не замечает",
          TripAuto.shouldProbe(near, origin: .zone, fix: nil, motion: nil, sinceMiss: 60), true)

    // Чистое смещение: шум раздувает путь, а не смещение.
    var straight = TripAuto.Drift()
    for index in 0..<4 { straight.add(fix(Double(index) * 111, t: Double(index) * 10)) }
    check("едем прямо 11 м/с — смещение то же", (straight.speed ?? 0).rounded(), 11)
    var jitter = TripAuto.Drift()
    // Скачки на 40 м туда и обратно каждые 5 с: по пути 8 м/с, по смещению — ноль.
    for index in 0..<8 { jitter.add(fix(index % 2 == 0 ? 0 : 40, t: Double(index) * 5)) }
    check("скачки туда-обратно: смещение не растёт", jitter.isDriving, false)
    var brief = TripAuto.Drift()
    brief.add(fix(0, t: 0)); brief.add(fix(150, t: 10))
    check("короче 20 секунд смещение не считается", brief.speed, nil)
    var long = TripAuto.Drift()
    for index in 0..<20 { long.add(fix(Double(index) * 50, t: Double(index) * 10)) }
    check("окно держит не дольше сорока секунд",
          (long.samples.last?.time ?? 0) - (long.samples.first?.time ?? 0) <= TripAuto.driftSpan + 10, true)

    // Проба: 111 м за 10 с — 11 м/с, 11 м за 8 с — 1,4 м/с.
    func probe(step meters: Double, every seconds: Double, count: Int) -> TripAuto.Probe {
        var probe = TripAuto.Probe(origin: .zone, startedAt: 0, zone: home)
        for index in 0..<count {
            probe.add(fix(200 + Double(index) * meters, t: Double(index) * seconds))
        }
        return probe
    }
    let racing = probe(step: 111, every: 10, count: 5)
    let strolling = probe(step: 11, every: 8, count: 8)
    let silent = TripAuto.Probe(origin: .zone, startedAt: 0, zone: home)
    // Пешеход у вокзала: отсчёты прыгают на 40 м туда и обратно, сам он
    // уходит на метр в секунду.
    var noisy = TripAuto.Probe(origin: .wander, startedAt: 0)
    for index in 0..<24 {
        noisy.add(fix(Double(index) * 5 + (index % 2 == 0 ? 0 : 40), t: Double(index) * 5))
    }
    check("едем: смещение держится не первый отсчёт", racing.driveRun >= TripAuto.driveSteps, true)
    check("едем: от начала пробы уехали", racing.net.rounded(), 444)
    check("идём: смещение не набирается", strolling.driveRun, 0)
    check("скачки GPS: по пути быстро, по смещению — нет", noisy.driveRun, 0)
    var rough = silent
    rough.add(fix(200, acc: 80, t: 0))
    check("грубый отсчёт в пробу не идёт", rough.first, nil)

    check("датчики уверены: в машине — едем сразу",
          TripAuto.verdict(silent, motion: motion(.drive), now: 1), .drive)
    check("неуверенное «в машине», никуда не уехали — ждём",
          TripAuto.verdict(silent, motion: motion(.drive, sure: false), now: 10), .wait)
    check("неуверенное «в машине» к концу окна, но стоим — отбой",
          TripAuto.verdict(silent, motion: motion(.drive, sure: false),
                           now: TripAuto.probeWindow), .away)
    check("неуверенное «в машине» к концу окна и уехали — едем",
          TripAuto.verdict(probe(step: 30, every: 10, count: 8),
                           motion: motion(.drive, sure: false), now: TripAuto.probeWindow), .drive)
    check("датчиков нет, смещение 40 км/ч — едем",
          TripAuto.verdict(racing, motion: nil, now: 40), .drive)
    check("датчики не знают, смещение 40 км/ч — едем",
          TripAuto.verdict(racing, motion: motion(.unknown, sure: false), now: 40), .drive)
    check("телефон в держателе «лежит», а смещение 40 км/ч — едем",
          TripAuto.verdict(racing, motion: motion(.still), now: 40), .drive)
    check("«идёт» уверенно — не едем, что бы ни показывала геопозиция",
          TripAuto.verdict(racing, motion: motion(.foot), now: 40), .wait)
    check("«идёт» уверенно, 45 с — отбой",
          TripAuto.verdict(racing, motion: motion(.foot), now: TripAuto.footProbe), .away)
    check("велосипед — отбой через 45 с",
          TripAuto.verdict(racing, motion: motion(.cycle), now: TripAuto.footProbe), .away)
    check("пешеход со скачками GPS, датчики не знают — не едем",
          TripAuto.verdict(noisy, motion: motion(.unknown, sure: false), now: 115), .wait)
    check("пешеход со скачками GPS, окно вышло — отбой",
          TripAuto.verdict(noisy, motion: nil, now: TripAuto.probeWindow), .away)
    check("минута ни с места — отбой, не дожидаясь трёх",
          TripAuto.verdict(silent, motion: nil, now: TripAuto.idleProbe), .away)
    check("минута ни с места, но датчики: в машине — ждём",
          TripAuto.verdict(silent, motion: motion(.drive, sure: false), now: TripAuto.idleProbe), .wait)
    check("идёт без датчиков: минута прошла, сдвинулся — слушаем дальше",
          TripAuto.verdict(strolling, motion: nil, now: TripAuto.idleProbe), .wait)
    check("идёт без датчиков: окно вышло — отбой",
          TripAuto.verdict(strolling, motion: nil, now: TripAuto.probeWindow), .away)

    // Прямая от места стоянки.
    let two = TripAuto.Memory(spots: [north(4_000), home], atCar: true)
    check("мест нет — прямой нет",
          TripAuto.lead(empty, origin: .wander, zone: nil, first: north(300)), nil)
    check("из зоны — от её центра",
          TripAuto.lead(two, origin: .zone, zone: home, first: north(300))?.from, home)
    check("длина прямой — расстояние до первого отсчёта",
          (TripAuto.lead(two, origin: .zone, zone: home, first: north(300))?.meters ?? 0).rounded(), 300)
    check("запасной сигнал — от ближайшего места",
          TripAuto.lead(two, origin: .wander, zone: nil, first: north(3_500))?.from, north(4_000))
    check("дальше 5 км прямую не рисуем",
          TripAuto.lead(near, origin: .wander, zone: nil, first: north(6_000)), nil)

    // Свидетельства езды и конец поездки.
    check("смещение 40 км/ч, датчиков нет — езда", TripAuto.rolling(straight, motion: nil), true)
    check("скачки GPS, датчиков нет — не езда", TripAuto.rolling(jitter, motion: nil), false)
    check("«идёт» уверенно — не езда, даже при быстром смещении",
          TripAuto.rolling(straight, motion: motion(.foot)), false)
    check("велосипед — не езда", TripAuto.rolling(straight, motion: motion(.cycle)), false)
    check("ползём в пробке, датчики: в машине",
          TripAuto.rolling(jitter, motion: motion(.drive, sure: false)), true)
    check("«лежит», а смещение быстрое — верим смещению",
          TripAuto.rolling(straight, motion: motion(.still)), true)
    check("неуверенное «идёт» не запрещает",
          TripAuto.rolling(straight, motion: motion(.foot, sure: false)), true)
    check("стоим на светофоре в машине", TripAuto.idling(motion(.drive)), true)
    check("неуверенное «в машине» стоянку не продлевает",
          TripAuto.idling(motion(.drive, sure: false)), false)
    check("без датчиков стоянку продлить нечем", TripAuto.idling(nil), false)

    // Проверка после поездки по истории датчиков.
    check("ехали почти всё время — поездка",
          TripAuto.wasDrive(.init(drive: 500, foot: 40, total: 600)), true)
    check("шли всё время — не поездка",
          TripAuto.wasDrive(.init(drive: 0, foot: 560, total: 600)), false)
    check("ехали пятую часть — не поездка",
          TripAuto.wasDrive(.init(drive: 120, foot: 400, total: 600)), false)
    check("ровно четверть — поездка",
          TripAuto.wasDrive(.init(drive: 150, foot: 300, total: 600)), true)
    check("история пуста — судить не по чему, оставляем",
          TripAuto.wasDrive(.init(drive: 0, foot: 0, total: 0)), true)

    let tail = TripAuto.Tail(moved: 0, alive: 0, meters: 5_000, points: 200, place: home)
    check("четыре минуты пятьдесят девять — ещё едем",
          TripAuto.shouldFinish(tail, motion: nil, now: TripAuto.stopGap - 1), false)
    check("пять минут без езды — приехали",
          TripAuto.shouldFinish(tail, motion: nil, now: TripAuto.stopGap), true)
    check("вышел и идёт — полторы минуты",
          TripAuto.shouldFinish(tail, motion: motion(.foot), now: TripAuto.footGap), true)
    check("неуверенное «идёт» — ждём все пять",
          TripAuto.shouldFinish(tail, motion: motion(.foot, sure: false), now: TripAuto.footGap), false)
    let jam = TripAuto.Tail(moved: 0, alive: TripAuto.idleCap - 10, meters: 5_000, points: 200,
                            place: home)
    check("пробка: датчики держат поездку",
          TripAuto.shouldFinish(jam, motion: motion(.drive), now: TripAuto.idleCap - 1), false)
    check("двадцать минут без шага — конец, что бы ни говорили датчики",
          TripAuto.shouldFinish(jam, motion: motion(.drive), now: TripAuto.idleCap), true)
}

group("TripLink: привязка Bluetooth машины") {
    check("уведомление: Bluetooth своей машины называет её",
          TripLink.startNotice(.bluetooth(car: "Lada Vesta")).body,
          "Lada Vesta на\u{00A0}связи по\u{00A0}Bluetooth\u{00A0}— считаем километры.")
    check("уведомление: заголовок один на все случаи",
          Set([TripLink.StartCause.auto, .command, .bluetooth(car: "X")].map { TripLink.startNotice($0).title }),
          ["Поездка началась"])
    check("уведомление: машина без имени — как автоматическая поездка",
          TripLink.startNotice(.bluetooth(car: "")).body, TripLink.startNotice(.auto).body)
    check("уведомление: из команды — до команды «Закончить»",
          TripLink.startNotice(.command).body.contains("Закончить поездку"), true)
    check("карточка: «Всегда» — пишет сам", TripAccess.always.autoNote(bound: false).hasPrefix("Записывает"), true)
    check("карточка: «При использовании» с Bluetooth — когда открыт в машине",
          TripAccess.whenInUse.autoNote(bound: true).hasPrefix("Начнёт поездку"), true)
    check("карточка: «При использовании» без Bluetooth — нужен «Всегда»",
          TripAccess.whenInUse.autoNote(bound: false), "Нужен доступ «Всегда»")
    let speaker = TripLink.Port(kind: .other, uid: "Speaker", name: "Динамик")
    let music = TripLink.Port(kind: .bluetooth, uid: "00:11:22:33:44:55-tacl", name: "Camry ")
    let calls = TripLink.Port(kind: .bluetooth, uid: "00:11:22:33:44:55-tsco", name: "camry")
    let buds = TripLink.Port(kind: .bluetooth, uid: "AA:BB:CC:DD:EE:FF-tacl", name: "Наушники")
    let carPlay = TripLink.Port(kind: .carPlay, uid: "CarPlay-1", name: "Rio")

    check("динамик не привязать", TripLink.bindable([speaker]) == nil, true)
    check("привязывается Bluetooth, а не динамик", TripLink.bindable([speaker, music]), music)
    check("CarPlay тоже привязывается", TripLink.bindable([carPlay]), carPlay)

    let camry = TripLink.Bond(carID: "А 001 АА 77", uid: music.uid, name: "Camry")
    let rio = TripLink.Bond(carID: "Rio", uid: carPlay.uid, name: carPlay.name)
    check("по идентификатору", TripLink.connected([music], bonds: [rio, camry]), camry.carID)
    check("звонки той же магнитолы — по имени", TripLink.connected([calls], bonds: [camry]), camry.carID)
    check("наушники — не машина", TripLink.connected([buds], bonds: [camry, rio]) == nil, true)
    check("динамик с тем же именем — не машина",
          TripLink.matches(TripLink.Port(kind: .other, uid: "x", name: "Camry"),
                           uid: camry.uid, name: camry.name), false)
    let twin = TripLink.Bond(carID: "Вторая", uid: "11:11:11:11:11:11-tacl", name: "Camry")
    check("одинаковые имена — решает идентификатор",
          TripLink.connected([music], bonds: [twin, camry]), camry.carID)
    check("пустое имя ни с чем не совпадает",
          TripLink.matches(TripLink.Port(kind: .bluetooth, uid: "z", name: " "), uid: "", name: ""), false)

    check("подключена машина — поездка её",
          TripLink.gate(connected: "Rio", defaultBound: true), .car("Rio"))
    check("своя машина молчит", TripLink.gate(connected: nil, defaultBound: true), .absent)
    check("машина не привязана — как раньше", TripLink.gate(connected: nil, defaultBound: false), .free)

    // Проба и Bluetooth.
    let home = GeoPoint(latitude: 55.7400, longitude: 37.6000)
    let left = TripAuto.Memory(spots: [home], atCar: false)
    let foot = TripAuto.Motion(mode: .foot, sure: true)
    check("своя машина подключена — слушаем даже ушедшего пешком",
          TripAuto.shouldProbe(left, origin: .wander, fix: nil, motion: foot, link: .car("Rio")), true)
    check("своя машина молчит — перемещение не слушаем",
          TripAuto.shouldProbe(TripAuto.Memory(), origin: .wander, fix: nil, motion: nil,
                               link: .absent), false)
    check("своя машина молчит — выход из зоны ждёт её минуту",
          TripAuto.shouldProbe(left, origin: .zone, fix: nil, motion: nil, link: .absent), true)

    func fix(_ meters: Double, t: Double) -> TripMath.Sample {
        TripMath.Sample(latitude: 55.7400 + meters / 111_195, longitude: 37.6000, accuracy: 10, time: t)
    }
    var crawl = TripAuto.Probe(origin: .zone, startedAt: 0)
    crawl.add(fix(0, t: 1))
    crawl.add(fix(80, t: 30))
    crawl.add(fix(160, t: 60))
    check("в своей машине хватает 150 м по прямой",
          TripAuto.verdict(crawl, motion: foot, link: .car("Rio"), now: 60), .drive)
    check("без привязки то же «идёт» — ушёл пешком",
          TripAuto.verdict(crawl, motion: foot, now: 60), .away)
    check("своя машина молчит — не едем, сколько ни проехали",
          TripAuto.verdict(crawl, motion: TripAuto.Motion(mode: .drive, sure: true), link: .absent,
                           now: 30), .wait)
    check("минута без своей машины — сдаёмся",
          TripAuto.verdict(crawl, motion: nil, link: .absent, now: TripLink.linkWait), .away)
    let parked = TripAuto.Probe(origin: .zone, startedAt: 0)
    check("в машине с мотором, но стоим — ждём, а не сдаёмся",
          TripAuto.verdict(parked, motion: nil, link: .car("Rio"), now: TripAuto.idleProbe + 1), .wait)
    check("три минуты стоим в машине — всё же сдаёмся",
          TripAuto.verdict(parked, motion: nil, link: .car("Rio"), now: TripAuto.probeWindow), .away)

    // Езда в своей машине: датчики «идёт» не обрезают поездку (журнал с
    // телефона 13–14.10.2026: 20 минут езды записались как 173 м).
    var road = TripAuto.Drift()
    road.add(fix(0, t: 0)); road.add(fix(90, t: 30))
    var crawl3 = TripAuto.Drift()
    crawl3.add(fix(0, t: 0)); crawl3.add(fix(60, t: 30))
    var jitter = TripAuto.Drift()
    jitter.add(fix(0, t: 0)); jitter.add(fix(20, t: 30))
    check("без привязки «идёт» перебивает смещение",
          TripAuto.rolling(road, motion: foot), false)
    check("своя машина на связи — «идёт» не довод, 3 м/с — едем",
          TripAuto.rolling(road, motion: foot, linked: true), true)
    check("своя машина, пробка 2 м/с — всё ещё едем",
          TripAuto.rolling(crawl3, motion: foot, linked: true), true)
    check("своя машина на стоянке, дрожание GPS — не едем",
          TripAuto.rolling(jitter, motion: nil, linked: true), false)
    check("своя машина, «в машине» у датчиков — едем и на светофоре",
          TripAuto.rolling(jitter, motion: TripAuto.Motion(mode: .drive, sure: false), linked: true), true)

    check("Bluetooth на месте — поездка идёт", TripLink.lost(since: nil, now: 1_000), false)
    check("мигнул — ещё не конец", TripLink.lost(since: 100, now: 100 + TripLink.linkGap - 1), false)
    check("пропал на минуту — приехали", TripLink.lost(since: 100, now: 100 + TripLink.linkGap), true)
}

group("TripTrack: маршрут поездки") {
    let a = GeoPoint(latitude: 55.740201, longitude: 37.595712)
    let near = GeoPoint(latitude: 55.740301, longitude: 37.595712)   // 11 м
    let far = GeoPoint(latitude: 55.741201, longitude: 37.595712)    // 111 м
    check("первая точка пишется", TripTrack.shouldAppend(a, after: nil), true)
    check("ближе 25 м — не пишется", TripTrack.shouldAppend(near, after: a), false)
    check("дальше 25 м — пишется", TripTrack.shouldAppend(far, after: a), true)

    let west = GeoPoint(latitude: -33.868820, longitude: -151.209296)
    let data = TripTrack.encode([a, far, west])
    check("восемь байт на точку", data.count, 24)
    check("запись и чтение сходятся", TripTrack.decode(data), [a, far, west])
    check("оборванный хвост отбрасывается", TripTrack.decode(data.dropLast(3)), [a, far])
    check("пустые данные — пустой маршрут", TripTrack.decode(Data()).isEmpty, true)

    let box = TripTrack.bounds([a, far, west])
    check("рамка: юго-запад", box?.southWest, GeoPoint(latitude: -33.868820, longitude: -151.209296))
    check("рамка: северо-восток", box?.northEast, GeoPoint(latitude: 55.741201, longitude: 37.595712))
    check("рамка пустого маршрута — nil", TripTrack.bounds([]) == nil, true)
    check("концы маршрута — первая и последняя точки", TripTrack.endpoints([a, far, west])?.end, west)
    check("у одной точки концов нет", TripTrack.endpoints([a]) == nil, true)

    var moscow = Calendar(identifier: .gregorian)
    moscow.timeZone = TimeZone(identifier: "Europe/Moscow")!
    // 8 октября 2026, 21:16 по Москве.
    let evening = Date(timeIntervalSince1970: 1_791_483_360)
    check("подпись карточки: дата с годом и временем", TripTrack.cardTitle(evening, calendar: moscow),
          "8 октября 2026, 21:16")
    check("заголовок экрана поездки", TripTrack.sheetTitle(evening, calendar: moscow), "Поездка 8 октября")

    check("40 секунд — меньше минуты", TripTrack.durationLabel(seconds: 40), "меньше минуты")
    check("42 минуты", TripTrack.durationLabel(seconds: 42 * 60 + 30), "42\u{00A0}мин")
    check("час и пять минут", TripTrack.durationLabel(seconds: 65 * 60), "1\u{00A0}ч 5\u{00A0}мин")
    check("ровно два часа", TripTrack.durationLabel(seconds: 7200), "2\u{00A0}ч")
    check("36 км за 30 минут — 72 км/ч", TripTrack.speedLabel(meters: 36_000, seconds: 1800), "72\u{00A0}км/ч")
    check("короче минуты скорости нет", TripTrack.speedLabel(meters: 500, seconds: 30) == nil, true)
}

// ---------------------------------------------------------------- каталог: возвращённые 14.10

group("CarCatalog: вторая очередь вернулась с кадрами") {
    check("Kia Soul", CarCatalog.slug(name: "Kia Soul"), "kia-soul")
    check("Киа Соул кириллицей", CarCatalog.slug(name: "Киа Соул"), "kia-soul")
    check("Grand Vitara — две группы", CarCatalog.slug(name: "Suzuki Grand Vitara"), "suzuki-grand-vitara")
    check("Сузуки Гранд Витара", CarCatalog.slug(name: "Сузуки Гранд Витара"), "suzuki-grand-vitara")
    check("просто Vitara — не Grand", CarCatalog.slug(name: "Suzuki Vitara") == nil, true)
}

group("CarCatalog: BMW по поколениям (14.10.2026)") {
    func bmw(_ name: String, _ generation: String? = nil) -> String? {
        CarCatalog.slug(name: name, generation: generation)
    }
    check("X5 2004 — E53", bmw("BMW X5 3.0i", "E53 (1999-2006)"), "bmw-x5-e53")
    check("X5 2010 — E70", bmw("BMW X5 xDrive35i", "(2010-2013)"), "bmw-x5-e70")
    check("X5 2016 — F15", bmw("BMW X5", "(2016)"), "bmw-x5-f15")
    check("X5 без года — G05", bmw("BMW X5 30d"), "bmw-x5")
    check("индекс сильнее года: X5 E70 2019", bmw("BMW X5 E70", "(2019)"), "bmw-x5-e70")
    check("X6 кириллицей 2012 — E71", bmw("БМВ Х6", "(2012)"), "bmw-x6-e71")
    check("X6 без года — G06", bmw("BMW X6"), "bmw-x6-g06")
    check("X7", bmw("BMW X7 M50i"), "bmw-x7-g07")
    check("X3 2014 — F25, старый слаг", bmw("BMW X3", "(2014)"), "bmw-x3")
    check("X3 2008 — E83", bmw("BMW X3 2.5si", "(2008)"), "bmw-x3-e83")
    check("X1 2013 — E84", bmw("BMW X1 sDrive18i", "(2013)"), "bmw-x1-e84")
    check("X1 без года — U11", bmw("BMW X1"), "bmw-x1-u11")
    check("X4 2017 — F26", bmw("BMW X4", "(2017)"), "bmw-x4-f26")
    check("X2", bmw("BMW X2 sDrive20i"), "bmw-x2-f39")
    check("530d 2019 — G30", bmw("BMW 530d", "(2019)"), "bmw-5-g30")
    check("523i 2000 — E39", bmw("BMW 523i", "(2000)"), "bmw-5-e39")
    check("520d без года — G60", bmw("BMW 520d"), "bmw-5-g60")
    check("525 2006 — E60 по году", bmw("BMW 525i", "(2006)"), "bmw-5-e60")
    check("730Ld 2012 — F01", bmw("BMW 730Ld", "(2012)"), "bmw-7-f01")
    check("745i 2004 — E65", bmw("BMW 745i", "(2004)"), "bmw-7-e65")
    check("740Li 2019 — G11", bmw("BMW 740Li", "(2019)"), "bmw-7-g11")
    check("318i 2002 — E46", bmw("BMW 318i", "(2002)"), "bmw-3-e46")
    check("118i 2009 — E87", bmw("BMW 118i", "(2009)"), "bmw-1-e87")
    check("120i 2015 — F20", bmw("BMW 120i", "(2015)"), "bmw-1-f20")
    check("420d 2016 — F32", bmw("BMW 420d Gran Coupe", "(2016)"), "bmw-4-f32")
    check("6 GT", bmw("BMW 630d GT", "(2018)"), "bmw-6-gt-g32")
    check("6-серия купе 2012 — F13, не GT", bmw("BMW 640i", "(2012)"), "bmw-6-f13")
    check("6-серия 2008 — кадра нет, nil", bmw("BMW 630i", "(2008)") == nil, true)
    check("Z4 2012 — E89", bmw("BMW Z4 sDrive23i", "(2012)"), "bmw-z4-e89")
    check("218i Active Tourer", bmw("BMW 218i Active Tourer", "(2017)"), "bmw-2-f45")
    check("530d GT 2012 — F07, не седан", bmw("BMW 530d GT", "(2012)"), "bmw-5-gt-f07")
    check("320d GT — F34, не седан", bmw("BMW 320d GT", "(2015)"), "bmw-3-gt-f34")
    check("218i Gran Coupe", bmw("BMW 218i Gran Coupe", "(2021)"), "bmw-2-f44")
    check("840i 2020 — G16", bmw("BMW 840i", "(2020)"), "bmw-8-g16")
    check("Z4 2020 — G29", bmw("BMW Z4 M40i", "(2020)"), "bmw-z4-g29")
    check("Z4 2008 — кадра нет, nil", bmw("BMW Z4", "(2008)") == nil, true)
    check("i4 — свой кадр, не 4-серия", bmw("BMW i4 eDrive40"), "bmw-i4")
    check("iX", bmw("BMW iX xDrive50"), "bmw-ix")
}

// ---------------------------------------------------------------- SyncPlan

group("SyncPlan: что уходит на сервер") {
    let carA = SyncPlan.Car(id: UUID(), name: "Mercedes-Benz GL-класс", odometer: 112_421, trackedKm: 5)
    let carB = SyncPlan.Car(id: UUID(), name: "KIA Rio", odometer: 64_230, trackedKm: 0)
    let start = Date(timeIntervalSinceReferenceDate: 800_000_000.1234)
    let trip = SyncPlan.Trip(id: UUID(), carID: carA.id, startedAt: start,
                             endedAt: start.addingTimeInterval(1_200), meters: 5_400.04, auto: true)
    let print: (SyncPlan.Car) -> String = SyncPlan.fingerprint

    let first = SyncPlan.outgoing([carA, carB], synced: [:], id: \.id, print: print)
    check("первая синхронизация — уходит всё", first.changed.count, 2)
    check("и удалять нечего", first.deleted, [])

    let synced = [carA.id: print(carA), carB.id: print(carB)]
    check("ничего не менялось — ничего не уходит",
          SyncPlan.outgoing([carA, carB], synced: synced, id: \.id, print: print).changed.count, 0)

    var driven = carA
    driven.odometer += 12
    let edit = SyncPlan.outgoing([driven, carB], synced: synced, id: \.id, print: print)
    check("пробег вырос — уходит только эта машина", edit.changed.map(\.id), [carA.id])

    let gone = SyncPlan.outgoing([carB], synced: synced, id: \.id, print: print)
    check("машину удалили — серверу уходит удаление", gone.deleted, [carA.id])
    check("а не правка", gone.changed.count, 0)

    var echoed = trip
    echoed.startedAt = Date(timeIntervalSinceReferenceDate: 800_000_000.123)
    echoed.meters = 5_400.0
    check("вернувшаяся с сервера поездка не считается изменённой",
          SyncPlan.fingerprint(echoed), SyncPlan.fingerprint(trip))
    var moved = trip
    moved.carID = carB.id
    check("поездку перенесли на другую машину — отпечаток другой",
          SyncPlan.fingerprint(moved) == SyncPlan.fingerprint(trip), false)

    check("курсор из цифр", SyncPlan.validCursor("1042"), "1042")
    check("пустой курсор — с начала", SyncPlan.validCursor("") == nil, true)
    check("мусор вместо курсора — с начала", SyncPlan.validCursor("12a") == nil, true)
}

// ---------------------------------------------------------------- CloudMath

group("CloudMath") {
    check("дыхание не опускается ниже 0.22",
          (0...300).allSatisfy { CloudMath.drive(level: 0, at: Double($0) / 10) >= 0.22 }, true)
    check("громкий мотор ведёт уровень сам", CloudMath.drive(level: 0.9, at: 1), 0.9)
    check("уровень выше 1 не уходит", CloudMath.drive(level: 3, at: 1), 1)
}

print("")
print("Состояний в каталоге: \(UIStateCatalog.all.count), "
      + "из них без ноды макета: \(UIStateCatalog.withoutNode.count).")

print("")
if failures == 0 {
    print("Все \(checks) проверок прошли.")
    exit(0)
} else {
    print("Провалено \(failures) из \(checks).")
    exit(1)
}
