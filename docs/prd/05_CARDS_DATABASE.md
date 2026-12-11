# Cards Database

## Document Role

This file defines only: the canonical card database, card IDs, card types, card destinations, card requirements, card ownership model, runtime representation, and card effect summaries for The Turf.

This file must not redefine:

market generation rules;
price scaling rules beyond base card prices;
role modifiers;
combat resolution flow;
AI scoring;
UI behavior;
random rules;
phase transitions.

Source of truth dependencies:

00_INDEX.md
03_IDS_AND_CONSTANTS.md
04_GAME_STATE_SCHEMA.md
06_ECONOMY_AND_MARKET.md
07_COMBAT_SYSTEM.md
08_ROLES.md
12_TURF_LEVELS.md
16_GAME_STATE_MANAGER_API.md
18_TEST_PLAN.md
20_LLM_AGENT_RULES.md

Implementation target:

Godot 4.6.2
GDScript
.tres Resources
GUT tests

Для будущей версии с клубами действует [каталог фракционной версии](#каталог-фракционной-версии). Разделы с исходными 16 картами, примерами хранения и проверками описывают базовый MVP. Правила доступа между партиями определены в [прогрессии фракций](22_FACTION_PROGRESSION.md).

## 1. Purpose

This file is the canonical source of truth for all cards in the MVP.

The card database must remain stable during MVP implementation.

LLM agents must not:

- add new cards;
- remove cards;
- rename card IDs;
- change card base prices;
- change card types;
- change card destinations;
- change card effects;
- reinterpret effect summaries as executable logic;
- move gameplay logic into UI.

## 2. Card Count

The base MVP contains exactly:

16 cards

Required card IDs:

informant
laundry
accountant
brothel
stash
workshop
district_control
cops
cartel
judge
thug
bruiser
cleaner
insider
saboteur
federal_raid

These IDs are defined in:

03_IDS_AND_CONSTANTS.md

## Каталог фракционной версии

Каталог будущей версии содержит 46 уникальных видов. Восемь наград каждой из четырёх банд и 14 общих видов перечислены ниже. Базовая цена указана в Nal. Расход на розыгрыш или обряд оплачивается отдельно. При покупке атака попадает в руку, экономика, статус и защита — на стол. Защиты с розыгрышем в свой ход активируются со стола. Очки, скидки, перевод украденного, выплата из банка и средства на карте учитываются отдельно.

В статическом описании вида задаются стабильный идентификатор, принадлежность, тип, назначение при покупке, базовая цена, тир, квест, ограничения и параметры эффекта. Открытие вида в кампании и состояние конкретной купленной копии хранятся отдельно. Источники формулировок — лист «Карты» файла «Каталог карт.xlsx» и раздел 5 задания. Обычные обряды перенесены в фазу рынка. Исключения для двух атак фанатиков действуют по их строкам ниже.

### Постоянный рынок

**Информатор** (`informant`) — Экономика · 5 Nal.

- Цена и расходы — При 1 своём Информаторе — 6, при 2 и более — 7.
- Деньги — +1 за каждую свою фазу дохода.
- Доход от всех своих Информаторов складывается.

**Тайник** (`stash`) — Статус · 8 Nal.

- Очки и эффекты — +1 VP при покупке.
- При уничтожении владелец теряет 1 VP.

**Головорез** (`thug`) — Атака · 2 Nal.

- Деньги — Кража до 6.
- Забирает незащищённые деньги одного соперника. Активные копы блокируют атаку, если вместе с Головорезом не сыгран Инсайдер.

**Прикормленные копы** (`cops`) — Защита · 2 Nal.

- Цена и расходы — Содержание: 1 каждые 3 фазы дохода. Для человека на сложности 5–10 — каждые 2.
- Очки и эффекты — Блокируют Головореза и Налётчика.
- После блокировки остаются активными. При неоплате отключаются. Повторная покупка доступна после отключения.

### Общая ротация

**Теневой бухгалтер** (`accountant`) — Экономика · 4 Nal.

- Цена и расходы — Для покупки нужен 1 VP. Серый кардинал может один раз обойти требование.
- Очки и эффекты — От кражи защищены 4 Nal с одним бухгалтером, 6 с двумя. Каждый следующий защищает ещё 1.
- Защищённые деньги остаются у владельца даже при успешной краже. Защита распространяется на все виды краж.

**Бордель** (`brothel`) — Экономика · 6 Nal.

- Деньги — +5 за дубль на двух кубиках дохода. С контактом «Чёрная касса» — +6 вместо +5.
- Бонус срабатывает только в фазу дохода владельца. Максимум один Бордель у игрока.

**Подпольная мастерская** (`workshop`) — Статус · 12 Nal.

- Очки и эффекты — +2 VP. Открывает место для одного «Контроля района».
- При уничтожении владелец теряет 2 VP. Мастерскую может защитить активный Картель.

**Контроль района** (`district_control`) — Статус · 15 Nal.

- Цена и расходы — Восстановление после рейда — 8. Первое восстановление Босса района — 7.
- Очки и эффекты — +3 VP при покупке или восстановлении.
- Для покупки или восстановления своих Мастерских должно быть больше, чем карт «Контроль района». Федеральный рейд уничтожает район и снимает 3 VP.

**Вооружённый картель** (`cartel`) — Защита · 6 Nal.

- Очки и эффекты — Защищает Тайники и Мастерские от разрушения.
- После защиты Тайника остаётся активным. После защиты Мастерской истощается. Истощённый Картель можно купить заново. Максимум один активный.

**Карманный судья** (`judge`) — Защита · 3 Nal.

- Очки и эффекты — Одна блокировка Диверсанта.
- Сохраняет выбранную экономическую карту и расходуется. Можно купить повторно. Максимум один активный Судья.

**Громила** (`bruiser`) — Атака · 5 Nal.

- Деньги — Кража до 8 ИЛИ +3 за уничтоженный Тайник.
- Очки и эффекты — Разрушение одного Тайника и потеря связанных с ним VP.
- Выбери ограбление или разгром до применения защиты. Копы не блокируют ограбление. Активный Картель блокирует разгром и остаётся активным.

**Инсайдер** (`insider`) — Атака · 3 Nal.

- Очки и эффекты — Головорез обходит активных копов.
- Разыгрывается из руки вместе с Головорезом против соперника с активными копами. Обе карты расходуются. Отдельной атаки не даёт.

**Диверсант** (`saboteur`) — Атака · 6 Nal.

- Очки и эффекты — Уничтожение одной экономической карты.
- Атакующий выбирает конкретную экономическую карту на столе соперника. Активный Судья блокирует атаку один раз и расходуется.

**Федеральный рейд** (`federal_raid`) — Атака · 14 Nal.

- Очки и эффекты — Уничтожение одного «Контроля района» (−3 VP) или «Дня явления» (потеря всех его VP).
- Копы, Картель и Судья не блокируют рейд. Владелец обычного района получает право на восстановление. «День явления» восстановлению не подлежит.

### Рейдеры

**Налётчик** (`raider`) — Квест 1 · тир I · Атака · 2 Nal.

- Деньги — Кража до 3. Ещё +2 из банка, если у цели осталось 0 Nal.
- Для бонуса нужно украсть хотя бы 1 Nal. Бухгалтер защищает деньги, активные копы блокируют Налётчика.

**Баррикада** (`barricade`) — Квест 2 · тир I · Защита · 4 Nal.

- Очки и эффекты — Сокращает первую результативную кражу за раунд на 3 Nal, минимум до нуля.
- Срабатывает автоматически после других первоначальных проверок защиты. Если красть уже нечего, заряд сохраняется. Максимум одна на столе у игрока.

**Скупка краденого** (`stolen_goods_fence`) — Квест 3 · тир I · Экономика · 7 Nal.

- Деньги — +2 из банка один раз за раунд.
- Срабатывает при первой своей атаке, которой удалось украсть хотя бы 1 Nal или уничтожить карту противника. Максимум одна Скупка на столе.

**Захваченный склад** (`seized_warehouse`) — Квест 4 · тир I · Статус · 10 Nal.

- Цена и расходы — Для покупки нужна успешная атака в предыдущем раунде.
- Очки и эффекты — +2 VP. Считается Мастерской.
- Условие покупки выполнено, если в предыдущем раунде ты украл хотя бы 1 Nal или уничтожил карту соперника. Склад учитывается для покупки района и атак. При разрушении теряется 2 VP.

**Элитный чистильщик** (`cleaner`) — Квест 5 · тир II · Атака · 9 Nal.

- Деньги — Кража до 14 ИЛИ +5 за уничтоженную Мастерскую.
- Очки и эффекты — Разгром Мастерской и пропуск ближайшего хода цели в фазе действий.
- Выбери режим заранее. При разгроме цель теряет VP здания (2 у базовой Мастерской). Картель блокирует разгром и истощается. Бухгалтер защищает деньги при краже.

**Засада в гаражах** (`garage_ambush`) — Квест 6 · тир II · Защита · 5 Nal.

- Деньги — +2 из банка при выполненном условии агрессии.
- Очки и эффекты — Разово уменьшает кражу у владельца на 6 Nal, минимум до нуля.
- При краже можно сбросить Засаду, в том числе после Баррикады. Для выплаты нужно самому украсть деньги или уничтожить чужую карту в текущем или прошлом раунде.

**Разборка трофеев** (`trophy_salvage`) — Квест 7 · тир II · Экономика · 7 Nal.

- Очки и эффекты — Скидка 2 Nal за кражу или 4 Nal за уничтожение чужой карты.
- Скидка действует на первую статусную карту в следующей фазе рынка. Нужна кража хотя бы 1 Nal или уничтожение в свой ход. Берётся наибольшая скидка. Остаток сгорает. Максимум одна Разборка.

**Большой налёт** (`grand_heist`) — Квест 8 · тир II · Атака · 14 Nal.

- Деньги — Кража до 8 у каждого из двух разных соперников.
- Очки и эффекты — Вместо одной кражи можно уничтожить Тайник или Мастерскую.
- Объяви обе цели и оба режима заранее. Защита применяется отдельно. Разгром снимает VP здания, без выплаты за снос и пропуска хода. Скупка срабатывает один раз, Разборка даёт лучшую из скидок.
- Победа над лидером. Только своя фракция, одна покупка за партию.

### Братки

**Смотрящий за точкой** (`lookout`) — Квест 1 · тир I · Защита · 3 Nal.

- Цена и расходы — Блокировка стоит 1 Nal.
- Очки и эффекты — Разовая защита одного Тайника.
- При попытке уничтожить твой Тайник можешь заплатить и сбросить Смотрящего, чтобы заблокировать атаку. Если Картель уже её остановил, Смотрящий остаётся.

**Сбор с точек** (`protection_racket`) — Квест 2 · тир I · Экономика · 4 Nal.

- Деньги — +1 в свою фазу дохода, пока есть охраняемый Тайник.
- Нужен хотя бы один свой Тайник и действующая защита от его разрушения: Смотрящий или Картель. Максимум один Сбор на столе.

**Свой двор** (`home_courtyard`) — Квест 3 · тир I · Статус · 8 Nal.

- Цена и расходы — Первая защита этого Двора Смотрящим бесплатна.
- Очки и эффекты — +1 VP. Считается Тайником.
- При первой защите Смотрящего можно сбросить без оплаты 1 Nal. При уничтожении Двора владелец теряет 1 VP.

**Разговор у гаражей** (`garage_talk`) — Квест 4 · тир I · Атака · 2 Nal.

- Деньги — Кража до 2. До 4 у недавнего нападавшего.
- Усиление действует, если выбранный соперник атаковал тебя или твою карту в этом или предыдущем раунде. Заблокированная атака тоже считается. Деньги защищает Бухгалтер.

**Берём под крышу** (`under_our_protection`) — Квест 5 · тир II · Защита · 3 Nal.

- Очки и эффекты — Провокация одного соперника. +1 VP за отбитую спровоцированную атаку.
- В свою фазу действий отметь свой Тайник или Мастерскую. В ближайший ход соперника первая сыгранная им карта, способная разрушить эту точку, обязана выбрать её и режим разрушения. Сама провокация не блокирует. Сбрось её после атаки или в конце хода цели. Общий предел — 1 VP за провокации за раунд. Только для членов фракции.

**Общак** (`common_fund`) — Квест 6 · тир II · Экономика · 7 Nal.

- Деньги — 1–3 в свою фазу дохода.
- База — 1. Добавь 1 за хотя бы одно своё здание под подходящей защитой. Ещё 1 — если в прошлом раунде защита отбила атаку на твоё статусное здание. Условия независимы. Максимум один Общак.

**Авторитет района** (`district_authority`) — Квест 7 · тир II · Статус · 12 Nal.

- Очки и эффекты — +2 VP. Ещё +1 VP, пока защищены два других своих статусных здания.
- Считается Мастерской. При потере условия дополнительное очко снимается, при восстановлении возвращается без накопления. Максимум один Авторитет.

**За район ответим** (`stand_for_the_block`) — Квест 8 · тир II · Защита · 8 Nal.

- Очки и эффекты — Провокация всех соперников и две бесплатные блокировки. +1 VP за первую успешную защиту благодаря этой провокации.
- В свой ход отметь 1–2 своих Тайника или Мастерских. До начала твоего следующего хода действий первая подходящая карта каждого соперника обязана атаковать подходящую отмеченную точку. Сыграть её добровольно. Две блокировки общие на всех, затем действует обычная защита. Общий предел — 1 VP за провокации за раунд. Эффект заканчивается и при завершении партии.
- Победа над лидером. Только своя фракция, одна покупка за партию.

### Экономисты

**Меняла** (`money_changer`) — Квест 1 · тир I · Экономика · 4 Nal.

- Деньги — +1 из банка раз за раунд при покупке другой карты.
- Учитывается фактически уплаченная цена от 5 Nal. Может сработать в раунд покупки Менялы. Максимум один Меняла на столе.

**Вывеска фонда** (`fund_sign`) — Квест 2 · тир I · Статус · 9 Nal.

- Цена и расходы — 7 вместо 9, если в эту фазу рынка уже уплачено от 5 Nal за одну другую карту.
- Очки и эффекты — +1 VP. Считается Тайником для атак и защиты.
- Начисляет очко при покупке. При уничтожении владелец теряет 1 VP.

**Липовый счёт** (`fake_invoice`) — Квест 3 · тир I · Атака · 2 Nal.

- Деньги — Кража до 2–4 в зависимости от покупок.
- Предел кражи у одного соперника растёт на 1 за каждую другую карту, купленную в фазе рынка текущего раунда, до 4. Бухгалтер защищает деньги.

**Подставная фирма** (`front_company`) — Квест 4 · тир I · Защита · 2 Nal.

- Очки и эффекты — Принимает один удар Диверсанта за выбранную экономическую карту.
- При покупке открыто привяжи Фирму к одной своей экономической карте. При её уничтожении Диверсантом сбрасывается Фирма. Если уже сработал Судья, Фирма остаётся. Привязка действует, пока обе карты на столе.

**Прачечная** (`laundry`) — Квест 5 · тир II · Экономика · 8 Nal.

- Цена и расходы — При 1 своей Прачечной — 10, при 2 и более — 12.
- Деньги — +2 в каждую свою фазу дохода за каждую Прачечную.
- Доход нескольких Прачечных складывается. Доступ открывается за пятый квест экономистов.

**Контрольный пакет** (`controlling_stake`) — Квест 6 · тир II · Статус · 12 Nal.

- Очки и эффекты — +2 VP. Скидка 1 Nal на первую покупку экономической карты в каждом раунде.
- Считается Мастерской для атак и строительства. Скидка от нескольких Пакетов не складывается. Действует в раунд покупки, если первая экономическая карта ещё не куплена. При уничтожении теряется 2 VP.

**Подставной холдинг** (`shell_holding`) — Квест 7 · тир II · Защита · 5 Nal.

- Очки и эффекты — Скидка 4 Nal на выкуп копии уничтоженной экономической карты.
- Раз за раунд запомни одну свою экономическую карту, уничтоженную соперником. Только в следующем рынке купи её копию по текущей цене со скидкой, даже вне витрины. Покупка обычная, пропущенный доход не возвращается. Максимум один Холдинг.

**Теневая биржа** (`shadow_exchange`) — Квест 8 · тир II · Экономика · 14 Nal.

- Очки и эффекты — Две разные карты без доплаты общей стоимостью до 22 Nal.
- В одну из следующих фаз рынка сбрось Биржу. Выбери две карты из своего открытого пула, минимум одна должна быть на витрине. Для порога учитывай цену с ростом за копии, до персональных скидок. Действуют условия владения и лимит покупки вида за раунд. Карты лидеров исключены. До активации Биржу может уничтожить Диверсант.
- Победа над лидером. Только своя фракция, одна покупка за партию.

### Фанатики

**Портрет вождя** (`leader_portrait`) — Квест 1 · тир I · Статус · 5 Nal.

- Цена и расходы — Пожертвование — 2 Nal, один раз на Портрет.
- Очки и эффекты — +1 VP после пожертвования.
- Обычный обряд оплачивается в свою фазу рынка. Обличитель и Отлучение позволяют оплатить обряд этого Портрета в фазе действий на условиях соответствующей карты. За фазу можно посвятить только одно здание. До этого Портрет даёт 0 VP. Уничтожается как Тайник, владелец теряет лишь очко, уже полученное за этот Портрет.

**Обличитель** (`accuser`) — Квест 2 · тир I · Атака · 2 Nal.

- Деньги — Кража до 2.
- После фактической кражи обоих Nal можно немедленно отдать оба украденных Nal за обряд одного своего ещё не посвящённого Портрета и закрепить на нём +1 VP. При краже 0 или 1 Nal этот выбор недоступен.
- Выбери соперника с большим количеством VP, чем у тебя. Бухгалтер защищает деньги. Если владелец отказался от обряда, у него остаются украденные деньги.

**Живая цепь** (`human_chain`) — Квест 3 · тир I · Защита · 2 Nal.

- Цена и расходы — Для блокировки сбрось одну боевую карту из руки вместе с Цепью.
- Очки и эффекты — Разовая защита своего статусного здания фанатиков.
- Решение принимается до уничтожения здания. Если выполняешь стоимость сброса, атака блокируется.

**Кружка для пожертвований** (`donation_cup`) — Квест 4 · тир I · Экономика · 3 Nal.

- Деньги — +1 в Кружку в начале каждой своей фазы дохода. Вместимость — 2.
- Очки и эффекты — Средства Кружки оплачивают пожертвования.
- При необходимости доплати из кошелька. При уничтожении Кружки её содержимое возвращается в банк. Максимум одна Кружка у игрока.

**Дом собраний** (`meeting_house`) — Квест 5 · тир II · Статус · 12 Nal.

- Цена и расходы — Пожертвование — 3 Nal, один раз на Дом.
- Очки и эффекты — +2 VP при покупке, ещё +1 VP после обряда. Максимум 3 VP.
- Обычное пожертвование оплачивается в свою фазу рынка. Отлучение также позволяет оплатить обряд этого Дома сразу после сноса. В обеих фазах действует предел одного посвящаемого здания. Считается Мастерской. При уничтожении снимаются все 2 или 3 VP, принесённые Домом.

**Отлучение** (`excommunication`) — Квест 6 · тир II · Атака · 5 Nal.

- Цена и расходы — Пожертвование оплачивается по цене выбранного обряда.
- Очки и эффекты — после фактического уничтожения чужого Тайника или его аналога можно немедленно оплатить обряд одного своего ещё не посвящённого Портрета или Дома. Действует цена выбранного обряда, можно использовать средства Кружки и доплатить из кошелька.
- Цель теряет VP уничтоженного здания. При блокировке обряда нет. Отказ от необязательного обряда или невозможность его оплатить не отменяют успешный снос.

**Десятина** (`tithe`) — Квест 7 · тир II · Экономика · 7 Nal.

- Деньги — 1–3 в кошелёк в начале своей фазы дохода.
- Получи 1 Nal и ещё по 1 за каждый свой Портрет или Дом с проведённым обрядом. Потолок — 3 Nal. Максимум одна Десятина на столе.

**День явления** (`apparition_day`) — Квест 8 · тир II · Статус · 13 Nal.

- Цена и расходы — Церемония — 4 Nal один раз. Кружка может покрыть часть суммы.
- Очки и эффекты — +2 VP при покупке. Церемония приносит ещё 1–3 VP. Всего до 5 VP.
- Оплати церемонию в свою фазу рынка с общим ограничением на одно здание. За неё получи 1 VP и ещё по 1 за каждое из максимум двух отдельных посвящённых зданий (Портретов или Домов). Все эти VP закреплены за Днём явления. Федеральный рейд снимает их все при уничтожении. Восстановление за 8 Nal недоступно.
- Победа над лидером. Только своя фракция, одна покупка за партию.

Обе перенесённые карты используют прежний CardId, механику и иллюстрацию. Для 30 новых видов ориентиром служат предметные значки криминального района. На этапе прототипа достаточно подписанных набросков на белом фоне.

## 3. Card Types

Cards use exactly four card types:

engine
status
defense
war

Card type constants are defined in:

CardTypes.gd

### 3.1. Engine Cards

Engine cards improve income or resource protection.

Engine cards are placed on the table after purchase.

### 3.2. Status Cards

Status cards provide Victory Points.

Status cards are placed on the table after purchase.

### 3.3. Defense Cards

Defense cards protect against specific War card effects.

Defense cards are placed on the table after purchase.

### 3.4. War Cards

War cards are attack cards.

War cards are placed into the player's hand after purchase and can be played during Action Phase.

## 4. Card Destinations

Cards use exactly two destinations:

table
hand

Destination constants are defined in:

CardDestinations.gd

Destination rules:

- Engine cards go to table.
- Status cards go to table.
- Defense cards go to table.
- War cards go to hand.

## 5. CardDefinition Resource Schema

Each card must be represented by a .tres Resource using:

res://data/resources/cards/CardDefinition.gd

Required schema:

class_name CardDefinition
extends Resource

@export var id: String
@export var title: String
@export_enum("engine", "status", "defense", "war") var type: String
@export var base_price: int
@export_enum("table", "hand") var destination: String
@export var max_per_player: int = 0
@export var effect_summary: String

## 6. CardDefinition Field Rules

Field	Rule
id	Must exist in GameIds.CARD_IDS
title	Display name only
type	Must exist in CardTypes.ALL
base_price	Must match this file
destination	Must exist in CardDestinations.ALL
max_per_player	0 means no explicit numeric limit
effect_summary	Display-only summary, not executable logic

## 7. Effect Summary Rule

effect_summary is for UI display and human readability only.

Gameplay systems must not parse effect_summary.

Correct:

CombatEngine resolves bruiser by card_id.
IncomeLogic resolves informant by card_id.
MarketLogic places purchased cards by type and destination.

Incorrect:

Parse effect_summary text and apply whatever it says.

That would be a beautiful little machine for manufacturing bugs.

## 8. Base MVP Card Database

| ID | Title | Type | Base Price | Destination | Effect Summary |
|---|---|---:|---|---|
| informant | Informant | engine | 5 | table | +1 Nal during Income |
| laundry | Laundry | engine | 8 | table | +2 Nal during Income |
| accountant | Shadow Accountant | engine | 4 | table | Protects Nal from theft |
| brothel | Brothel | engine | 6 | table | On doubles from 2d6, grants +5 Nal |
| stash | Stash | status | 8 | table | +1 Victory Point |
| workshop | Underground Workshop | status | 12 | table | +2 Victory Points |
| district_control | District Control | status | 15 | table | +3 Victory Points |
| cops | Friendly Cops | defense | 2 | table | Blocks Thug |
| cartel | Armed Cartel | defense | 6 | table | Blocks destruction of Stash and Workshop |
| judge | Pocket Judge | defense | 3 | table | Blocks Saboteur once |
| thug | Thug | war | 2 | hand | Steals up to 6 Nal |
| bruiser | Bruiser | war | 5 | hand | Steal Nal or destroy Stash |
| cleaner | Elite Cleaner | war | 9 | hand | Steal Nal or destroy Workshop |
| insider | Insider | war | 3 | hand | Modifier that ignores Cops |
| saboteur | Saboteur | war | 6 | hand | Destroys an Engine card |
| federal_raid | Federal Raid | war | 14 | hand | Destroys District Control |

## 9. Card Resource Files

Each card must have exactly one .tres Resource.

Required files:

res://data/resources/cards/informant.tres
res://data/resources/cards/laundry.tres
res://data/resources/cards/accountant.tres
res://data/resources/cards/brothel.tres
res://data/resources/cards/stash.tres
res://data/resources/cards/workshop.tres
res://data/resources/cards/district_control.tres
res://data/resources/cards/cops.tres
res://data/resources/cards/cartel.tres
res://data/resources/cards/judge.tres
res://data/resources/cards/thug.tres
res://data/resources/cards/bruiser.tres
res://data/resources/cards/cleaner.tres
res://data/resources/cards/insider.tres
res://data/resources/cards/saboteur.tres
res://data/resources/cards/federal_raid.tres

## 10. Engine Cards

Engine cards are stored in:

player["engine"]

Engine state is defined in:

04_GAME_STATE_SCHEMA.md

### 10.1. Informant

Field	Value
ID	informant
Title	Informant
Type	engine
Base Price	5
Destination	table
Runtime Field	player["engine"]["informers"]
Effect Owner	IncomeLogic.gd

Effect:

Each Informant gives +1 Nal during Income.

Runtime representation:

player["engine"]["informers"] += 1

Price scaling is defined in:

06_ECONOMY_AND_MARKET.md

### 10.2. Laundry

Field	Value
ID	laundry
Title	Laundry
Type	engine
Base Price	8
Destination	table
Runtime Field	player["engine"]["laundries"]
Effect Owner	IncomeLogic.gd

Effect:

Each Laundry gives +2 Nal during Income.

Runtime representation:

player["engine"]["laundries"] += 1

Price scaling is defined in:

06_ECONOMY_AND_MARKET.md

### 10.3. Shadow Accountant

Field	Value
ID	accountant
Title	Shadow Accountant
Type	engine
Base Price	4
Destination	table
Runtime Field	player["engine"]["accountants"]
Effect Owner	CombatEngine.gd / PriceLogic.gd for previews

Effect:

Protects Nal from theft.

Runtime representation:

player["engine"]["accountants"] += 1

Protected Nal calculation is defined in:

06_ECONOMY_AND_MARKET.md
07_COMBAT_SYSTEM.md

### 10.4. Brothel

Field	Value
ID	brothel
Title	Brothel
Type	engine
Base Price	6
Destination	table
Runtime Field	player["engine"]["brothel"]
Effect Owner	IncomeLogic.gd

Effect:

If the Income 2d6 roll is a double, Brothel gives +5 Nal.

If the player has the black_cash contact:

Brothel bonus becomes +6 Nal instead of +5 Nal.

Runtime representation:

player["engine"]["brothel"] = true

Card limit:

A player can have only one Brothel because the runtime field is boolean.

## 11. Status Cards

Status cards are stored in:

player["status_buildings"]

Status building state is defined in:

04_GAME_STATE_SCHEMA.md

### 11.1. Stash

Field	Value
ID	stash
Title	Stash
Type	status
Base Price	8
Destination	table
Runtime Field	player["status_buildings"]["stash"]
Effect Owner	MarketLogic.gd / CombatEngine.gd

Effect:

Gives +1 Victory Point.

Runtime representation on purchase:

player["status_buildings"]["stash"] += 1
player["vp"] += 1

Can be destroyed by:

bruiser with mode destroy_stash

### 11.2. Underground Workshop

Field	Value
ID	workshop
Title	Underground Workshop
Type	status
Base Price	12
Destination	table
Runtime Field	player["status_buildings"]["workshop"]
Effect Owner	MarketLogic.gd / CombatEngine.gd

Effect:

Gives +2 Victory Points.

Runtime representation on purchase:

player["status_buildings"]["workshop"] += 1
player["vp"] += 2

Can be destroyed by:

cleaner with mode destroy_workshop

### 11.3. District Control

Field	Value
ID	district_control
Title	District Control
Type	status
Base Price	15
Destination	table
Runtime Field	player["status_buildings"]["district_control"]
Effect Owner	MarketLogic.gd / CombatEngine.gd

Effect:

Gives +3 Victory Points.

Runtime representation on purchase:

player["status_buildings"]["district_control"] += 1
player["vp"] += 3

Purchase requirement:

player["status_buildings"]["district_control"] < player["status_buildings"]["workshop"]

Can be destroyed by:

federal_raid with mode destroy_district

Federal Raid destruction sets:

player["status_buildings"]["can_rebuild_district_for_8"] = true

Rebuild pricing and rules are defined in:

06_ECONOMY_AND_MARKET.md
07_COMBAT_SYSTEM.md

## 12. Defense Cards

Defense cards are stored in:

player["defense"]

Defense state is defined in:

04_GAME_STATE_SCHEMA.md

Defense behavior is defined in:

07_COMBAT_SYSTEM.md

### 12.1. Friendly Cops

Field	Value
ID	cops
Title	Friendly Cops
Type	defense
Base Price	2
Destination	table
Runtime Field	player["defense"]["cops_active"]
Effect Owner	DefenseResolver.gd / IncomeLogic.gd

Effect:

Blocks Thug unless Insider modifier is used.

Runtime representation on purchase:

player["defense"]["cops_active"] = true
player["defense"]["cops_timer"] = 0

Cops upkeep is defined in:

06_ECONOMY_AND_MARKET.md

Card limit:

A player can have only one active Cops state because the runtime field is boolean.

### 12.2. Armed Cartel

Field	Value
ID	cartel
Title	Armed Cartel
Type	defense
Base Price	6
Destination	table
Runtime Field	player["defense"]["cartel_state"]
Effect Owner	DefenseResolver.gd

Effect:

Blocks destruction of Stash and Workshop by level 2/3 attack cards.

Runtime representation on purchase:

player["defense"]["cartel_state"] = DefenseStates.ACTIVE

Valid states:

none
active
depleted

Combat rules:

- Cartel blocks destruction of Stash and Workshop.
- Cartel does not reduce stolen Nal.
- Cartel is depleted only by Cleaner according to combat rules.

Card limit:

A player can have only one Cartel state because the runtime field is a single state value.

### 12.3. Pocket Judge

Field	Value
ID	judge
Title	Pocket Judge
Type	defense
Base Price	3
Destination	table
Runtime Field	player["defense"]["judge_state"]
Effect Owner	DefenseResolver.gd

Effect:

Blocks Saboteur once.

Runtime representation on purchase:

player["defense"]["judge_state"] = DefenseStates.ACTIVE

After blocking Saboteur:

player["defense"]["judge_state"] = DefenseStates.NONE

Card limit:

A player can have only one Judge state because the runtime field is a single state value.

## 13. War Cards

War cards are stored in:

player["hand"]

War card effects are resolved by:

CombatEngine.gd

Combat rules are defined in:

07_COMBAT_SYSTEM.md

### 13.1. Thug

Field	Value
ID	thug
Title	Thug
Type	war
Base Price	2
Destination	hand
Runtime Field	player["hand"]
Effect Owner	CombatEngine.gd

Effect:

Steals up to 6 Nal.

Defense interaction:

Blocked by active Cops unless Insider modifier is used.

Required mode:

none

### 13.2. Bruiser

Field	Value
ID	bruiser
Title	Bruiser
Type	war
Base Price	5
Destination	hand
Runtime Field	player["hand"]
Effect Owner	CombatEngine.gd

Bruiser requires an attack mode.

Allowed modes:

steal_nal
destroy_stash

Mode effects:

Mode	Effect
steal_nal	Steal up to 8 Nal
destroy_stash	Destroy one Stash; attacker gains +3 Nal; target loses 1 Victory Point

Rules:

- The attacker chooses the mode before resolution.
- The mode cannot change after resolve_attack begins.
- If destroy_stash is blocked, there is no fallback to steal_nal.
- If the target has no Stash, destroy_stash is invalid.

### 13.3. Elite Cleaner

Field	Value
ID	cleaner
Title	Elite Cleaner
Type	war
Base Price	9
Destination	hand
Runtime Field	player["hand"]
Effect Owner	CombatEngine.gd

Cleaner requires an attack mode.

Allowed modes:

steal_nal
destroy_workshop

Mode effects:

Mode	Effect
steal_nal	Steal up to 14 Nal
destroy_workshop	Destroy one Workshop; attacker gains +5 Nal; target loses 2 Victory Points; target skips next Action

Rules:

- If destroy_workshop succeeds, target["skip_next_action"] = true.
- If destruction is blocked by Cartel, skip_next_action is not applied.
- Cleaner changes the target's active Cartel to depleted according to combat rules.
- If the target has no Workshop, destroy_workshop is invalid.

### 13.4. Insider

Field	Value
ID	insider
Title	Insider
Type	war
Base Price	3
Destination	hand
Runtime Field	player["hand"]
Effect Owner	CombatEngine.gd

Effect:

Acts as a modifier that allows an attack to ignore Cops.

Modifier behavior:

- Insider may be used as a modifier in an attack payload.
- Insider is consumed when used as a modifier.
- Insider must be removed from hand after successful attack resolution or valid blocked resolution where the modifier was applied.
- Insider does not directly steal Nal or destroy buildings by itself.

Required clarification:

The exact list of attacks compatible with Insider must be finalized in 07_COMBAT_SYSTEM.md.

Default MVP rule:

Insider can be used with Thug to ignore Cops.

### 13.5. Saboteur

Field	Value
ID	saboteur
Title	Saboteur
Type	war
Base Price	6
Destination	hand
Runtime Field	player["hand"]
Effect Owner	CombatEngine.gd

Effect:

Destroys one Engine card.

Defense interaction:

Blocked by active Judge.

Required target condition:

Target must have at least one destroyable Engine card.

Required clarification:

The exact target selection rule for which Engine card is destroyed must be finalized in 07_COMBAT_SYSTEM.md.

Default MVP rule:

The attacker selects the specific Engine card type to destroy.

Allowed engine targets:

informant
laundry
accountant
brothel

### 13.6. Federal Raid

Field	Value
ID	federal_raid
Title	Federal Raid
Type	war
Base Price	14
Destination	hand
Runtime Field	player["hand"]
Effect Owner	CombatEngine.gd

Federal Raid requires mode:

destroy_district

Effect:

Destroy one District Control.
Target loses 3 Victory Points.
Target can rebuild District Control for 8 Nal.

Runtime effect on target:

target["status_buildings"]["district_control"] -= 1
target["vp"] -= 3
target["status_buildings"]["can_rebuild_district_for_8"] = true

Required target condition:

Target must have at least one District Control.

## 14. Runtime Card Storage

Cards are not stored as Resource instances in runtime state.

Runtime state stores:

- card IDs;
- counters;
- booleans;
- state strings.

### 14.1. Engine Runtime Storage

"engine": {
	"informers": 0,
	"laundries": 0,
	"accountants": 0,
	"brothel": false
}

### 14.2. Status Runtime Storage

"status_buildings": {
	"stash": 0,
	"workshop": 0,
	"district_control": 0,
	"can_rebuild_district_for_8": false
}

### 14.3. Defense Runtime Storage

"defense": {
	"cops_active": false,
	"cops_timer": 0,
	"cartel_state": DefenseStates.NONE,
	"judge_state": DefenseStates.NONE
}

### 14.4. War Runtime Storage

"hand": []

War cards are stored as card IDs in hand:

player["hand"].append(GameIds.CARD_THUG)

## 15. Card Limits

### 15.1. General Rule

max_per_player = 0 means:

No explicit numeric limit from the CardDefinition field.

However, runtime representation can still imply a practical limit.

### 15.2. Counter-Based Cards

These cards use counters and can have multiple copies unless restricted elsewhere:

informant
laundry
accountant
stash
workshop
district_control

### 15.3. Boolean or State-Based Cards

These cards are limited by runtime representation:

brothel
cops
cartel
judge

Rules:

- Brothel uses a boolean field.
- Cops use active/timer fields.
- Cartel uses one state field.
- Judge uses one state field.

A player cannot stack multiple independent copies of these cards unless the PRD is explicitly updated.

### 15.4. War Cards

War cards are stored in hand and can have multiple copies.

Per-round purchase rule:

A player cannot buy more than 1 copy of the same card_id in the same round.

This rule is enforced by:

player["purchased_this_round"]

## 16. Card Requirements

### 16.1. Purchase Requirements

Card ID	Requirement
district_control	district_control < workshop
brothel	Player does not already have Brothel
cops	Player does not already have active Cops
cartel	Player does not already have active Cartel
judge	Player does not already have active Judge
All other cards	No special purchase requirement unless defined by another system

Role-based exceptions and discounts are defined in:

08_ROLES.md

Price and market validation rules are defined in:

06_ECONOMY_AND_MARKET.md

### 16.2. Action Requirements

Card ID	Requirement
thug	Valid target with stealable Nal unless blocked
bruiser	Valid target and selected mode
cleaner	Valid target and selected mode
insider	Valid compatible attack payload
saboteur	Target has destroyable Engine card
federal_raid	Target has District Control and mode destroy_district

Detailed action validation is defined in:

07_COMBAT_SYSTEM.md

## 17. Base Price Table

Base prices are fixed.

Card ID	Base Price
informant	5
laundry	8
accountant	4
brothel	6
stash	8
workshop	12
district_control	15
cops	2
cartel	6
judge	3
thug	2
bruiser	5
cleaner	9
insider	3
saboteur	6
federal_raid	14

These values must not be changed during MVP implementation.

Dynamic price scaling and modifiers are defined in:

06_ECONOMY_AND_MARKET.md
08_ROLES.md
10_STREET_DEALS_AND_DEBTS.md
12_TURF_LEVELS.md

## 18. Victory Point Values

Status cards grant Victory Points on purchase.

Card ID	VP Value
stash	1
workshop	2
district_control	3

These values are also used by WinnerResolver for status building tie-break calculations.

Tie-break rules are defined in:

02_CORE_LOOP_AND_PHASES.md

## 19. Attack Mode Requirements

Card ID	Requires Mode	Allowed Modes
thug	No	none
bruiser	Yes	steal_nal, destroy_stash
cleaner	Yes	steal_nal, destroy_workshop
insider	No direct mode	used as modifier
saboteur	No	target engine selection required
federal_raid	Yes	destroy_district

Attack mode constants are defined in:

03_IDS_AND_CONSTANTS.md

Combat behavior is defined in:

07_COMBAT_SYSTEM.md

## 20. Defense Interaction Summary

Defense Card	Blocks	Notes
cops	thug	Does not block Thug if Insider modifier is applied
cartel	destroy_stash, destroy_workshop	Does not reduce stolen Nal
judge	saboteur	Blocks once, then becomes none

Detailed defense resolution is defined in:

07_COMBAT_SYSTEM.md

## 21. Market Availability Groups

Market availability is defined here only as card grouping.

Market generation rules are defined in:

06_ECONOMY_AND_MARKET.md

### 21.1. Always Available Cards

[
	"informant",
	"stash",
	"thug",
	"cops"
]

### 21.2. Rotating Market Pool

[
	"laundry",
	"accountant",
	"brothel",
	"workshop",
	"district_control",
	"cartel",
	"judge",
	"bruiser",
	"cleaner",
	"insider",
	"saboteur",
	"federal_raid"
]

## 22. Card Logic Ownership

Card ID	Main Logic Owner	Secondary Owner
informant	IncomeLogic.gd	PriceLogic.gd
laundry	IncomeLogic.gd	PriceLogic.gd
accountant	CombatEngine.gd	PriceLogic.gd
brothel	IncomeLogic.gd	ContactLogic.gd
stash	MarketLogic.gd	CombatEngine.gd
workshop	MarketLogic.gd	CombatEngine.gd
district_control	MarketLogic.gd	CombatEngine.gd
cops	DefenseResolver.gd	IncomeLogic.gd
cartel	DefenseResolver.gd	none
judge	DefenseResolver.gd	none
thug	CombatEngine.gd	AttackValidator.gd
bruiser	CombatEngine.gd	AttackValidator.gd
cleaner	CombatEngine.gd	AttackValidator.gd
insider	CombatEngine.gd	AttackValidator.gd
saboteur	CombatEngine.gd	DefenseResolver.gd
federal_raid	CombatEngine.gd	AttackValidator.gd

UI owns none of these effects.

## 23. Resource Validation Requirements

Card Resources are valid only if:

- every required card has exactly one .tres file;
- every .tres id exists in GameIds.CARD_IDS;
- every .tres type exists in CardTypes.ALL;
- every .tres destination exists in CardDestinations.ALL;
- every .tres base_price matches this file;
- every .tres effect_summary is non-empty;
- there are no duplicate card IDs;
- CARD_IDS contains exactly 16 IDs for the base MVP or 46 for the faction catalog;
- every card in CARD_IDS has a Resource file.

## 24. GameState Validation Requirements

GameStateValidator must verify:

- every card ID in player["hand"] exists in GameIds.CARD_IDS;
- every card ID in player["hand"] is a War card;
- every card ID in player["purchased_this_round"] exists in GameIds.CARD_IDS;
- purchased_this_round has no duplicates;
- engine counters are >= 0;
- status building counters are >= 0;
- defense state values are valid;
- boolean cards use boolean runtime fields;
- status building VP does not become negative;
- player VP does not become negative;
- no player owns an impossible District Control count according to validation policy.

## 25. Required GUT Tests

Recommended test file:

res://tests/unit/test_cards_database.gd

Minimum required tests:

- CardDefinition.gd exists.
- All card Resources for the target catalog load successfully (16 in the base MVP, 46 in the faction version).
- Every card Resource has a valid ID.
- Every card Resource has a valid type.
- Every card Resource has a valid destination.
- Every card Resource has the correct base price.
- Every card Resource has a non-empty title.
- Every card Resource has a non-empty effect_summary.
- No duplicate card IDs exist.
- Engine cards have destination table.
- Status cards have destination table.
- Defense cards have destination table.
- War cards have destination hand.
- Always available cards exist in CARD_IDS.
- Rotating market cards exist in CARD_IDS.
- Always available and rotating market pools do not overlap.
- CARD_IDS matches the target catalog (16 base MVP cards or 46 faction-version cards).

Additional integration tests:

- Buying Informant increments informers.
- Buying Laundry increments laundries.
- Buying Accountant increments accountants.
- Buying Brothel sets brothel to true.
- Buying Stash increments stash and VP by 1.
- Buying Workshop increments workshop and VP by 2.
- Buying District Control increments district_control and VP by 3.
- Buying Cops activates cops.
- Buying Cartel sets cartel_state to active.
- Buying Judge sets judge_state to active.
- Buying War cards adds card IDs to hand.

## 26. Implementation Notes For LLM Agents

When implementing card Resources or card-related logic:

- Do not change card IDs.
- Do not change card prices.
- Do not change card effects.
- Do not add new cards.
- Do not remove cards.
- Do not infer new hidden effects.
- Do not parse effect_summary.
- Do not write card effect logic in UI.
- Use constants from 03_IDS_AND_CONSTANTS.md.
- Keep each source file under 250 lines.
- Add or update GUT tests.

If a rule is unclear, do not invent a new rule inside implementation.

Add the issue to:

21_OPEN_QUESTIONS_AND_FIXES.md

## 27. Acceptance Criteria

This file is complete when:

- all 16 MVP cards are listed;
- every card has a stable ID;
- every card has a type;
- every card has a base price;
- every card has a destination;
- every card has an effect summary;
- runtime storage for each card category is clear;
- card requirements are listed;
- card limits are listed;
- attack mode requirements are listed;
- defense interactions are summarized;
- market availability groups are listed;
- card logic ownership is explicit;
- Resource validation requirements are clear;
- GUT test requirements are clear;
- no UI logic is defined here;
- no AI scoring is defined here;
- no market generation algorithm is defined here.

## 28. Final Rule

Cards are fixed data.

Logic modules may interpret card IDs according to this file and their own system specs.

UI may display cards.

No system may secretly invent new card behavior just because it feels helpful.
