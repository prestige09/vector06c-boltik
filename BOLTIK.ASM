; ============================================================
; БОЛТИК - платформер для Вектор-06Ц (КР580ВМ80А)
; BOLTIK - a platformer for the Vector-06C (Intel 8080 compatible)
; Загрузка с 0100h / loads at 0100h
;
; ЭКРАН / SCREEN: 256x256, 4 плоскости / planes, y=0 внизу / at bottom
;   E000h - Болтик и текст / Boltik and text
;   C000h - платформы / platforms
;   A000h - предметы / items
;   8000h - враги и снаряды / enemies and shots
;   Адрес / address = плоскость/plane + (x/8)*256 + y
; ПОРТЫ / PORTS: 00h-03h ППА/PPI, 08h-0Bh ВИ53/8253, 0Ch палитра/palette
; КЛАВИШИ / KEYS: стрелки/arrows, пробел/space, ВК/Enter = пауза/pause
; ============================================================

 ORG 100H

; ------------------------------------------------------------
; Старт: стек, квази-диск выкл., RET в векторе прерывания, палитра
; Entry: stack, RAM disk off, RET at interrupt vector, palette
; ------------------------------------------------------------
START: DI                   ; запретить прерывания / disable interrupts
 LXI SP,8000H
 XRA A
 OUT 10H                    ; управление квази-диском / RAM disk control
 MVI A,0C9H
 STA 38H
 CALL MINIT                 ; Мелодию и ритм с начала / Restart tune and rhythm
 CALL CLS                   ; Очистка экрана 8000h-FFFFh / Clear screen 8000h-FFFFh
 LXI H,PALT+15
 CALL SETPAL                ; Запись 16 цветов палитры по HL (конец таблицы) / Load 16 palette colours from HL (table end)

; ------------------------------------------------------------
; Новая игра: заставка, затем обнуление счета, 3 жизни
; New game: title screen, then reset score, 3 lives
; ------------------------------------------------------------
NEWGAM: CALL TITLE          ; Заставка: две страницы, листаются стрелками и по таймеру / Title: two pages, flipped by arrows or timer
 LXI H,0
 SHLD SCORE                 ; счет в сотнях, BCD / score in hundreds, BCD
 XRA A
 STA LEVEL                  ; номер уровня 0-71 / level 0-71
 INR A
 STA LVBCD                  ; номер уровня BCD / level number, BCD
 MVI A,3
 STA LIVES                  ; жизни / lives

; ------------------------------------------------------------
; Загрузка уровня: DATA+LEVEL*62, копия крепежа и врагов в ОЗУ
; Load level: DATA+LEVEL*62, copy items and enemies to RAM
; ------------------------------------------------------------
LOAD: CALL CLS              ; Очистка экрана 8000h-FFFFh / Clear screen 8000h-FFFFh
; HL = DATA + LEVEL*62 / HL = DATA + LEVEL*62
 LXI H,DATA                 ; 72 уровня по 62 байта: карта 32, предметы 10, враги 20 / 72 levels, 62 bytes each: map 32, items 10, enemies 20
 LXI D,62
 LDA LEVEL                  ; номер уровня 0-71 / level 0-71
LD1: ORA A
 JZ LD2
 DAD D
 DCR A
 JMP LD1
LD2: SHLD MAP               ; адрес карты / map address
 LXI D,32
 DAD D
 LXI D,GEMS                 ; предметы: x,y / items: x,y
 MVI B,30
LD3: MOV A,M
 STAX D
 INX H
 INX D
 DCR B
 JNZ LD3
 CALL INIT2                 ; Типы врагов, снаряды, ящик, виды предметов для уровня / Enemy types, shots, crate, item kinds for the level
; платформы / platforms
 MVI C,0

; ------------------------------------------------------------
; Рисуем платформы по карте 16x16
; Draw platforms from the 16x16 map
; ------------------------------------------------------------
TROW: MVI B,0
TCOL: PUSH B
 CALL SOLID                 ; NZ, если на карте платформа в точке x=B, ряд C / NZ if the map has a platform at x=B, row C
 JZ TNO
 MOV A,B
 RRC
 RRC
 RRC
 ADI 0C0H
 MOV D,A
 MOV A,C
 ADD A
 ADD A
 ADD A
 ADD A
 MOV E,A
 LXI H,TILE                 ; Плитка платформы / Platform tile
 MVI C,2
 CALL BLIT                  ; Копирование C колонок по 16 байт / Copy C columns of 16 bytes
TNO: POP B
 MOV A,B
 ADI 16
 MOV B,A
 JNZ TCOL
 INR C
 MOV A,C
 CPI 16
 JNZ TROW
 LXI H,GEMS                 ; предметы: x,y / items: x,y
 LXI D,KIND                 ; виды предметов / item kinds
 MVI A,5
 STA LEFT                   ; осталось предметов / items left

; ------------------------------------------------------------
; Рисуем пять предметов (гайка, шайба, шпилька)
; Draw five items (nut, washer, stud)
; ------------------------------------------------------------
GD: PUSH PSW
 MOV B,M
 INX H
 MOV C,M
 INX H
 PUSH H
 PUSH D
 LDAX D
 CALL GDRAW                 ; Предмет вида A в двух плоскостях / Item of kind A in two planes
 POP D
 POP H
 INX D
 POP PSW
 DCR A
 JNZ GD
; жизни / lives
 LDA LIVES                  ; жизни / lives
 MVI B,0

; ------------------------------------------------------------
; Значки жизней и начальное положение игрока
; Life icons and player start position
; ------------------------------------------------------------
LV: PUSH PSW
 PUSH B
 MVI C,240
 LXI H,HERO_S               ; Болтик: 16 поз x 4 сдвига / Boltik: 16 poses x 4 shifts
 MVI D,0E0H
 CALL DRAW                  ; Сдвинутый заранее спрайт (B=x, C=y, D=плоскость) / Pre-shifted sprite (B=x, C=y, D=plane)
 POP B
 MOV A,B
 ADI 16
 MOV B,A
 POP PSW
 DCR A
 JNZ LV
 CALL SHOWSC
 LXI D,0F8F4H
 LXI H,SLV                  ; Текстовые строки (коды шрифта) / Text strings (font codes)
 CALL PSTR                  ; Вывод строки до байта 255 / Print string up to byte 255
 LDA LVBCD                  ; номер уровня BCD / level number, BCD
 CALL PBYTE                 ; Вывод двух BCD-цифр из A / Print two BCD digits from A
 XRA A
 STA POSE                   ; поза / pose
 STA FACE                   ; направление (0 вправо, 8 влево) / facing (0 right, 8 left)
 LXI H,1010H
 SHLD PX                    ; X Болтика / Boltik X
 SHLD OP                    ; старая позиция / old position
 XRA A
 STA VY                     ; вертикальная скорость / vertical speed

; ------------------------------------------------------------
; ГЛАВНЫЙ ЦИКЛ: один проход за кадр (50 Гц)
; MAIN LOOP: one pass per frame (50 Hz)
; ------------------------------------------------------------
MAIN: CALL SYNC             ; Ждать кадр, СРАЗУ опросить клавиши (порт 3 = и скролл), затем звук / Wait frame, scan keys AT ONCE (port 3 is also scroll), then sound
 CALL PUPD                  ; Обновление Болтика без мерцания / Flicker-free update of Boltik
 LDA ETYPE+0                ; типы врагов: 0 колючка,1 метатель,2 дрон / enemy types: 0 spiker,1 launcher,2 drone
 STA ETV                    ; тип рисуемого врага / type being drawn
 LXI H,FOES+0               ; 6 врагов по 5 байт / 6 enemies, 5 bytes each
 LXI D,OE+0                 ; старые позиции врагов / old enemy positions
 CALL EDRAW                 ; Отрисовка врага по его типу / Draw an enemy by its type
 LDA ETYPE+1                ; типы врагов: 0 колючка,1 метатель,2 дрон / enemy types: 0 spiker,1 launcher,2 drone
 STA ETV                    ; тип рисуемого врага / type being drawn
 LXI H,FOES+5               ; 6 врагов по 5 байт / 6 enemies, 5 bytes each
 LXI D,OE+2                 ; старые позиции врагов / old enemy positions
 CALL EDRAW                 ; Отрисовка врага по его типу / Draw an enemy by its type
 LDA ETYPE+2                ; типы врагов: 0 колючка,1 метатель,2 дрон / enemy types: 0 spiker,1 launcher,2 drone
 STA ETV                    ; тип рисуемого врага / type being drawn
 LXI H,FOES+10              ; 6 врагов по 5 байт / 6 enemies, 5 bytes each
 LXI D,OE+4                 ; старые позиции врагов / old enemy positions
 CALL EDRAW                 ; Отрисовка врага по его типу / Draw an enemy by its type
 LDA ETYPE+3                ; типы врагов: 0 колючка,1 метатель,2 дрон / enemy types: 0 spiker,1 launcher,2 drone
 STA ETV                    ; тип рисуемого врага / type being drawn
 LXI H,FOES+15              ; 6 врагов по 5 байт / 6 enemies, 5 bytes each
 LXI D,OE+6                 ; старые позиции врагов / old enemy positions
 CALL EDRAW                 ; Отрисовка врага по его типу / Draw an enemy by its type
 LDA ETYPE+4                ; типы врагов: 0 колючка,1 метатель,2 дрон / enemy types: 0 spiker,1 launcher,2 drone
 STA ETV                    ; тип рисуемого врага / type being drawn
 LXI H,FOES+20              ; 6 врагов по 5 байт / 6 enemies, 5 bytes each
 LXI D,OE+8                 ; старые позиции врагов / old enemy positions
 CALL EDRAW                 ; Отрисовка врага по его типу / Draw an enemy by its type
 LDA ETYPE+5                ; типы врагов: 0 колючка,1 метатель,2 дрон / enemy types: 0 spiker,1 launcher,2 drone
 STA ETV                    ; тип рисуемого врага / type being drawn
 LXI H,FOES+25              ; 6 врагов по 5 байт / 6 enemies, 5 bytes each
 LXI D,OE+10                ; старые позиции врагов / old enemy positions
 CALL EDRAW                 ; Отрисовка врага по его типу / Draw an enemy by its type
 LXI H,SHOTS+0              ; 3 снаряда по 5 байт / 3 shots, 5 bytes each
 LXI D,OS+0                 ; старые позиции снарядов / old shot positions
 CALL SDRAW                 ; Отрисовка снаряда: мячик или капля / Draw a shot: ball or drop
 LXI H,SHOTS+5              ; 3 снаряда по 5 байт / 3 shots, 5 bytes each
 LXI D,OS+2                 ; старые позиции снарядов / old shot positions
 CALL SDRAW                 ; Отрисовка снаряда: мячик или капля / Draw a shot: ball or drop
 LXI H,SHOTS+10             ; 3 снаряда по 5 байт / 3 shots, 5 bytes each
 LXI D,OS+4                 ; старые позиции снарядов / old shot positions
 CALL SDRAW                 ; Отрисовка снаряда: мячик или капля / Draw a shot: ball or drop
 LDA KEYS                   ; стрелки и ВК / arrows and Enter
 ANI 4
 CNZ PAUSE                  ; Пауза по клавише ВК / Pause on the Enter key
 LDA KEYS                   ; стрелки и ВК / arrows and Enter
 ANI 10H
 JZ NOL
 LDA PX                     ; X Болтика / Boltik X
 ORA A
 JZ NOL
 SUI 2
 STA PX                     ; X Болтика / Boltik X
 MVI A,8
 STA FACE                   ; направление (0 вправо, 8 влево) / facing (0 right, 8 left)

; ------------------------------------------------------------
; Движение вправо
; Move right
; ------------------------------------------------------------
NOL: LDA KEYS               ; стрелки и ВК / arrows and Enter
 ANI 40H
 JZ NOR
 LDA PX                     ; X Болтика / Boltik X
 CPI 240                    ; правый край / right edge
 JZ NOR
 ADI 2
 STA PX                     ; X Болтика / Boltik X
 XRA A
 STA FACE                   ; направление (0 вправо, 8 влево) / facing (0 right, 8 left)

; ------------------------------------------------------------
; Прыжок (только с опоры)
; Jump (only when standing)
; ------------------------------------------------------------
NOR: LDA TICK               ; счетчик кадров / frame counter
 INR A
 STA TICK                   ; счетчик кадров / frame counter
; прыжок только с опоры / jump only when standing
 CALL GROUND                ; NZ, если под ногами платформа / NZ if a platform is under the feet
 JZ AIR
 LDA VY                     ; вертикальная скорость / vertical speed
 ORA A
 JZ ONG
 JP AIR
ONG: XRA A
 STA VY                     ; вертикальная скорость / vertical speed
 LDA KEYS                   ; стрелки и ВК / arrows and Enter
 ANI 20H
 MOV B,A
 LDA SPACE                  ; пробел / space bar
 ORA B
 JZ VDONE
 XRA A
 STA TICK                   ; счетчик кадров / frame counter
 MVI A,7
 STA VY                     ; вертикальная скорость / vertical speed
 LXI H,FXJUMP               ; Эффекты: делитель на каждый кадр ... 0 / Effects: one divisor per frame ... 0
 SHLD SFXP                  ; текущий эффект / current effect
 JMP MOVEV

; ------------------------------------------------------------
; Гравитация: скорость уменьшается через кадр
; Gravity: speed drops every other frame
; ------------------------------------------------------------
AIR: LDA TICK               ; счетчик кадров / frame counter
 ANI 1
 JNZ MOVEV
 LDA VY                     ; вертикальная скорость / vertical speed
    ; предел скорости падения -6 / max fall -6
 CPI 0FAH
 JZ MOVEV
 DCR A
 STA VY                     ; вертикальная скорость / vertical speed
MOVEV: LDA VY               ; вертикальная скорость / vertical speed
 ORA A
 JZ VDONE
 JM DOWN
 MOV B,A

; ------------------------------------------------------------
; Подъем по одной точке
; Rise one pixel at a time
; ------------------------------------------------------------
UP: LDA PY                  ; Y Болтика (снизу) / Boltik Y (from bottom)
 CPI 224
 JNC VDONE
 INR A
 STA PY                     ; Y Болтика (снизу) / Boltik Y (from bottom)
 DCR B
 JNZ UP
 JMP VDONE                  ; Выбор позы: 0-1 стоит, 2-5 бег, 6 прыжок, 7 падение / Pick pose: 0-1 idle, 2-5 run, 6 jump, 7 fall

; ------------------------------------------------------------
; Падение по одной точке с проверкой приземления
; Fall pixel by pixel, checking for landing
; ------------------------------------------------------------
DOWN: CMA
 INR A
 MOV B,A
DN: CALL GROUND             ; NZ, если под ногами платформа / NZ if a platform is under the feet
 JNZ LAND
 LDA PY                     ; Y Болтика (снизу) / Boltik Y (from bottom)
 DCR A
 STA PY                     ; Y Болтика (снизу) / Boltik Y (from bottom)
 JZ DIE
 DCR B
 JNZ DN
 JMP VDONE                  ; Выбор позы: 0-1 стоит, 2-5 бег, 6 прыжок, 7 падение / Pick pose: 0-1 idle, 2-5 run, 6 jump, 7 fall
LAND: XRA A
 STA VY                     ; вертикальная скорость / vertical speed

; ------------------------------------------------------------
; Выбор позы: 0-1 стоит, 2-5 бег, 6 прыжок, 7 падение
; Pick pose: 0-1 idle, 2-5 run, 6 jump, 7 fall
; ------------------------------------------------------------
VDONE:
; поза: 0,1 стоит, 2-5 бег, 6 прыжок, 7 падение / pose: 0,1 idle  2-5 run  6 jump  7 fall
 CALL GROUND                ; NZ, если под ногами платформа / NZ if a platform is under the feet
 JNZ PGR
 LDA VY                     ; вертикальная скорость / vertical speed
 ORA A
 MVI B,7
 JM PSET
 MVI B,6
 JMP PSET
PGR: LDA KEYS               ; стрелки и ВК / arrows and Enter
 ANI 50H
 JZ PIDLE
 LDA TICK                   ; счетчик кадров / frame counter
 RRC
 RRC
 ANI 3
 ADI 2
 MOV B,A
 JMP PSET
PIDLE: MVI B,0
 LDA TICK                   ; счетчик кадров / frame counter
 ANI 70H
 JNZ PSET
 MVI B,1
PSET: LDA FACE              ; направление (0 вправо, 8 влево) / facing (0 right, 8 left)
 ADD B
 STA POSE                   ; поза / pose
; предметы / crystals
 XRA A
 STA GI                     ; номер предмета / item index
 LXI H,GEMS                 ; предметы: x,y / items: x,y
 MVI B,5

; ------------------------------------------------------------
; Сбор предметов: очки по виду, последний = уровень пройден
; Collect items: score by kind, last one clears the level
; ------------------------------------------------------------
GC: PUSH B
 PUSH H
 MOV B,M
 INX H
 MOV C,M
 MOV A,C
 CPI 255                    ; конец/нет объекта? / end / no object?
 JZ GC1
 CALL HIT                   ; CY=1, если Болтик касается объекта в B,C / CY=1 if Boltik touches the object at B,C
 JNC GC1
 CALL GCLR                  ; Стереть предмет / Erase an item
 POP H
 PUSH H
 INX H
    ; предмет взят / taken
 MVI M,255
 LDA LEFT                   ; осталось предметов / items left
 DCR A
 STA LEFT                   ; осталось предметов / items left
 LXI H,FXGEM
 SHLD SFXP                  ; текущий эффект / current effect
 LDA GI                     ; номер предмета / item index
 MOV E,A
 MVI D,0
 LXI H,KIND                 ; виды предметов / item kinds
 DAD D
 MOV A,M
 ADD A
 INR A
 CALL ADDSC                 ; Прибавить A сотен очков (двоично-десятично) / Add A hundreds to the score (BCD)
 LDA LEFT                   ; осталось предметов / items left
 ORA A
 JZ WIN
GC1: LDA GI                 ; номер предмета / item index
 INR A
 STA GI                     ; номер предмета / item index
 POP H
 POP B
 INX H
 INX H
 DCR B
 JNZ GC
 LXI H,FOES+0               ; 6 врагов по 5 байт / 6 enemies, 5 bytes each
 CALL ENEMY                 ; Движение врага, столкновение, прыжок сверху (HL: x,y,dx,min,max) / Enemy move, collision, stomp (HL: x,y,dx,min,max)
 LXI H,FOES+5               ; 6 врагов по 5 байт / 6 enemies, 5 bytes each
 CALL ENEMY                 ; Движение врага, столкновение, прыжок сверху (HL: x,y,dx,min,max) / Enemy move, collision, stomp (HL: x,y,dx,min,max)
 LXI H,FOES+10              ; 6 врагов по 5 байт / 6 enemies, 5 bytes each
 CALL ENEMY                 ; Движение врага, столкновение, прыжок сверху (HL: x,y,dx,min,max) / Enemy move, collision, stomp (HL: x,y,dx,min,max)
 LXI H,FOES+15              ; 6 врагов по 5 байт / 6 enemies, 5 bytes each
 CALL ENEMY                 ; Движение врага, столкновение, прыжок сверху (HL: x,y,dx,min,max) / Enemy move, collision, stomp (HL: x,y,dx,min,max)
 LXI H,FOES+20              ; 6 врагов по 5 байт / 6 enemies, 5 bytes each
 CALL ENEMY                 ; Движение врага, столкновение, прыжок сверху (HL: x,y,dx,min,max) / Enemy move, collision, stomp (HL: x,y,dx,min,max)
 LXI H,FOES+25              ; 6 врагов по 5 байт / 6 enemies, 5 bytes each
 CALL ENEMY                 ; Движение врага, столкновение, прыжок сверху (HL: x,y,dx,min,max) / Enemy move, collision, stomp (HL: x,y,dx,min,max)
 LXI H,SHOTS+0              ; 3 снаряда по 5 байт / 3 shots, 5 bytes each
 CALL SHOT                  ; Движение снаряда и попадание в Болтика (x,y,dx,dy,время) / Move a shot and test hit (x,y,dx,dy,life)
 LXI H,SHOTS+5              ; 3 снаряда по 5 байт / 3 shots, 5 bytes each
 CALL SHOT                  ; Движение снаряда и попадание в Болтика (x,y,dx,dy,время) / Move a shot and test hit (x,y,dx,dy,life)
 LXI H,SHOTS+10             ; 3 снаряда по 5 байт / 3 shots, 5 bytes each
 CALL SHOT                  ; Движение снаряда и попадание в Болтика (x,y,dx,dy,время) / Move a shot and test hit (x,y,dx,dy,life)
 CALL AI                    ; Стрельба метателей и дронов / Launchers and drones shoot
 CALL CRATE                 ; Ящик «?»: появление в случайном месте / Mystery crate: random spawn
 CALL MUSLV                 ; Тема уровня: опасность = самый грозный враг (0-2), вариант = уровень mod 3 / Level theme: danger = scariest living enemy (0-2), variant = level mod 3
 JMP MAIN                   ; ГЛАВНЫЙ ЦИКЛ: один проход за кадр (50 Гц) / MAIN LOOP: one pass per frame (50 Hz)
; HL -> x,y,dx,мин,макс / HL -> x,y,dx,min,max

; ------------------------------------------------------------
; Движение врага, столкновение, прыжок сверху (HL: x,y,dx,min,max)
; Enemy move, collision, stomp (HL: x,y,dx,min,max)
; ------------------------------------------------------------
ENEMY: PUSH H
 INX H
 MOV A,M
 POP H
 CPI 255                    ; конец/нет объекта? / end / no object?
 RZ
 PUSH H
    ; координата X / x
 MOV B,M
 INX H
    ; координата Y / y
 MOV C,M
 INX H
    ; скорость по X / dx
 MOV D,M
 INX H
 MOV A,B
 ADD D
 MOV B,A
 CMP M
 JZ TURN
 INX H
 CMP M
 JNZ KEEP
TURN: MOV A,D
 CMA
 INR A
 MOV D,A
KEEP: POP H
 MOV M,B
 INX H
 INX H
 MOV M,D
 DCX H
    ; B,C = враг / B,C = enemy
 CALL HIT                   ; CY=1, если Болтик касается объекта в B,C / CY=1 if Boltik touches the object at B,C
 RNC
 LDA VY                     ; вертикальная скорость / vertical speed
 ORA A
 JP DIE
 LDA PY                     ; Y Болтика (снизу) / Boltik Y (from bottom)
 SUI 4
 CMP C
 JC DIE
    ; раздавлен / stomped
 MVI M,255
 LXI H,FXSTOMP
 SHLD SFXP                  ; текущий эффект / current effect
 MVI A,5
 STA VY                     ; вертикальная скорость / vertical speed
 MVI A,2
 JMP ADDSC                  ; Прибавить A сотен очков (двоично-десятично) / Add A hundreds to the score (BCD)
; CY, если игрок касается объекта в B,C / carry if player touches object at B,C

; ------------------------------------------------------------
; CY=1, если Болтик касается объекта в B,C
; CY=1 if Boltik touches the object at B,C
; ------------------------------------------------------------
HIT: LDA PX                 ; X Болтика / Boltik X
 SUB B
 ADI 11
 CPI 23
 RNC
 LDA PY                     ; Y Болтика (снизу) / Boltik Y (from bottom)
 SUB C
 ADI 11
 CPI 23
 RET

; ------------------------------------------------------------
; Уровень пройден: танец, картинка, финал после 72-го
; Level cleared: dance, picture, finale after 72
; ------------------------------------------------------------
WIN: LXI SP,8000H
 LXI H,FXWIN
 SHLD SFXP                  ; текущий эффект / current effect
 MVI A,5
 CALL ADDSC                 ; Прибавить A сотен очков (двоично-десятично) / Add A hundreds to the score (BCD)
 CALL DANCE                 ; Танец после уровня / Dance after a level
 LDA LVBCD                  ; номер уровня BCD / level number, BCD
 ADI 1
 DAA                        ; десятичная коррекция / decimal adjust
 STA LVBCD                  ; номер уровня BCD / level number, BCD
 LDA LEVEL                  ; номер уровня 0-71 / level 0-71
 INR A
 STA LEVEL                  ; номер уровня 0-71 / level 0-71
 CALL AWARD                 ; Картинка за каждый десятый уровень / Picture for every tenth level
 LDA LEVEL                  ; номер уровня 0-71 / level 0-71
 CPI 72                     ; все уровни? / all levels?
 JNZ LOAD
 CALL PARTY                 ; Финал: танец всех персонажей и поздравление / Finale: all characters dance, congratulations
 CALL PRIZE                 ; Распаковка большой призовой картинки (RLE) в видеопамять / Unpack the big prize picture (RLE) into video RAM
 LXI H,SWIN
 JMP OVER                   ; Конец игры: счет, ввод имени, таблица / Game over: score, name entry, table

; ------------------------------------------------------------
; Потеря жизни
; Lose a life
; ------------------------------------------------------------
DIE: LXI SP,8000H
 LXI H,FXDIE
 SHLD SFXP                  ; текущий эффект / current effect
 MVI A,8
 CALL FLASH                 ; Вспышка рамки на полсекунды / Flash the border for half a second
 LDA LIVES                  ; жизни / lives
 DCR A
 STA LIVES                  ; жизни / lives
 JNZ LOAD
 LXI H,SOVER
; конец игры, HL = заголовок / end of game, HL = caption

; ------------------------------------------------------------
; Конец игры: счет, ввод имени, таблица
; Game over: score, name entry, table
; ------------------------------------------------------------
OVER: PUSH H
 LXI H,FXOVER
 SHLD SFXP                  ; текущий эффект / current effect
 CALL CLS                   ; Очистка экрана 8000h-FFFFh / Clear screen 8000h-FFFFh
 POP H
 LXI D,0EBC8H
 CALL PSTR                  ; Вывод строки до байта 255 / Print string up to byte 255
 LXI D,0EBB0H
 LXI H,SSC
 CALL PSTR                  ; Вывод строки до байта 255 / Print string up to byte 255
 CALL PSCORE
 MVI B,100
OV1: CALL NEWK              ; Ждать кадр, вернуть только что нажатые клавиши / Wait a frame, return newly pressed keys
 DCR B
 JNZ OV1
 LXI H,TXTN                 ; Тексты ввода имени / Name entry texts
 CALL PTAB                  ; Вывод списка строк: колонка, y, текст, 255 ... 0 / Print a list: column, y, text, 255 ... 0
 LXI H,0B0BH
 SHLD NAME                  ; имя игрока / player name
 MVI A,11
 STA NAME+2                 ; имя игрока / player name
 MVI C,14
 MVI A,11
 CALL NCH                   ; Вывод буквы имени (A=код, C=колонка) / Draw a name letter (A=code, C=column)
 MVI C,15
 MVI A,11
 CALL NCH                   ; Вывод буквы имени (A=код, C=колонка) / Draw a name letter (A=code, C=column)
 MVI C,16
 MVI A,11
 CALL NCH                   ; Вывод буквы имени (A=код, C=колонка) / Draw a name letter (A=code, C=column)
 LXI H,NAME                 ; имя игрока / player name
 MVI B,3
 MVI C,14

; ------------------------------------------------------------
; Ввод трех букв: вверх/вниз выбор, пробел далее
; Enter three letters: up/down choose, space next
; ------------------------------------------------------------
NL: CALL NEWK               ; Ждать кадр, вернуть только что нажатые клавиши / Wait a frame, return newly pressed keys
 MOV E,A
 ANI 20H
 JZ N1
 MOV A,M
 INR A
 CPI 37
 JC N0
 XRA A
N0: MOV M,A
N1: MOV A,E
 ANI 80H
 JZ N2
 MOV A,M
 DCR A
 JP N3
 MVI A,36
N3: MOV M,A
N2: MOV A,E
 ANI 1
 JNZ NSEL
 LDA TICK                   ; счетчик кадров / frame counter
 INR A
 STA TICK                   ; счетчик кадров / frame counter
 ANI 16
 MOV A,M
 JZ N4
 XRA A
N4: CALL NCH                ; Вывод буквы имени (A=код, C=колонка) / Draw a name letter (A=code, C=column)
 JMP NL                     ; Ввод трех букв: вверх/вниз выбор, пробел далее / Enter three letters: up/down choose, space next
NSEL: MOV A,M
 CALL NCH                   ; Вывод буквы имени (A=код, C=колонка) / Draw a name letter (A=code, C=column)
 INX H
 INR C
 DCR B
 JNZ NL
; поиск места в таблице / find place in the table
 LXI H,TABLE+4
 MVI B,0

; ------------------------------------------------------------
; Поиск места результата в таблице
; Find the score's place in the table
; ------------------------------------------------------------
FIND: LDA SCORE+1           ; счет в сотнях, BCD / score in hundreds, BCD
 CMP M
 JC NEXT
 JNZ FOUND
 DCX H
 LDA SCORE                  ; счет в сотнях, BCD / score in hundreds, BCD
 CMP M
 INX H
 JC NEXT
 JNZ FOUND
NEXT: LXI D,5
 DAD D
 INR B
 MOV A,B
 CPI 5
 JNZ FIND
 CALL HALL                  ; Экран Hall of Fame / Hall of Fame screen
; не в пятерке: результат под таблицей / not in the top five: show own result under the table
 LXI D,0EA20H
 LXI H,NAME                 ; имя игрока / player name
 MVI B,3
OWN: MOV A,M
 CALL PCH                   ; Вывод символа A в колонке D, строке E / Print glyph A at column D, line E
 INX H
 DCR B
 JNZ OWN
 INR D
 INR D
 CALL PSCORE
 JMP W2

; ------------------------------------------------------------
; Сдвиг нижних строк и запись нового рекорда
; Shift lower rows and store the new record
; ------------------------------------------------------------
FOUND: PUSH B
 LXI H,TABLE+19
 LXI D,TABLE+24
 MVI A,4
 SUB B
 JZ NOSH
 MOV C,A
 ADD A
 ADD A
 ADD C
 MOV C,A
SH9: MOV A,M
 STAX D
 DCX H
 DCX D
 DCR C
 JNZ SH9
NOSH: POP B
 MOV A,B
 ADD A
 ADD A
 ADD B
 MOV E,A
 MVI D,0
 LXI H,TABLE                ; Таблица рекордов: 3 буквы, счет BCD (2 байта) / High scores: 3 letters, BCD score (2 bytes)
 DAD D
 XCHG
 LXI H,NAME                 ; имя игрока / player name
 MVI B,3
W1: MOV A,M
 STAX D
 INX H
 INX D
 DCR B
 JNZ W1
 LDA SCORE                  ; счет в сотнях, BCD / score in hundreds, BCD
 STAX D
 INX D
 LDA SCORE+1                ; счет в сотнях, BCD / score in hundreds, BCD
 STAX D
 CALL HALL                  ; Экран Hall of Fame / Hall of Fame screen
W2: CALL NEWK               ; Ждать кадр, вернуть только что нажатые клавиши / Wait a frame, return newly pressed keys
 ANI 1
 JZ W2
 JMP NEWGAM                 ; Новая игра: заставка, затем обнуление счета, 3 жизни / New game: title screen, then reset score, 3 lives

; ------------------------------------------------------------
; Экран Hall of Fame
; Hall of Fame screen
; ------------------------------------------------------------
HALL: CALL CLS              ; Очистка экрана 8000h-FFFFh / Clear screen 8000h-FFFFh
 LXI H,TXTH
 CALL PTAB                  ; Вывод списка строк: колонка, y, текст, 255 ... 0 / Print a list: column, y, text, 255 ... 0
 JMP SHOWT                  ; Вывод пяти рекордов / Print five records

; ------------------------------------------------------------
; Вывод буквы имени (A=код, C=колонка)
; Draw a name letter (A=code, C=column)
; ------------------------------------------------------------
NCH: MOV D,A
 MOV A,C
 ADI 0E0H
 PUSH D
 MOV E,D
 MOV D,A
 MOV A,E
 MVI E,120
 CALL PCH                   ; Вывод символа A в колонке D, строке E / Print glyph A at column D, line E
 POP D
 RET

; ------------------------------------------------------------
; Заставка: две страницы, листаются стрелками и по таймеру
; Title: two pages, flipped by arrows or timer
; ------------------------------------------------------------
TITLE: XRA A
 STA TRACK                  ; номер темы / theme number
 CALL MINIT                 ; Мелодию и ритм с начала / Restart tune and rhythm
 XRA A
 STA PAGE                   ; страница меню / menu page
TSHOW: CALL CLS             ; Очистка экрана 8000h-FFFFh / Clear screen 8000h-FFFFh
 MVI A,250
 STA PTIM                   ; таймер страницы / page timer
 LDA PAGE                   ; страница меню / menu page
 ORA A
 JNZ PG2
 LXI H,LOGO                 ; Логотип / Logo
 LXI D,0CBE8H
 MVI C,9
 CALL BLIT                  ; Копирование C колонок по 16 байт / Copy C columns of 16 bytes
 LXI H,TXT1                 ; Тексты главного меню / Main menu texts
 CALL PTAB                  ; Вывод списка строк: колонка, y, текст, 255 ... 0 / Print a list: column, y, text, 255 ... 0
 CALL SHOWT                 ; Вывод пяти рекордов / Print five records
 CALL TBINIT                ; Начальные положения трех мячиков заставки / Start positions of the three title balls
 LXI H,2A00H
 SHLD PX                    ; X Болтика / Boltik X
 SHLD OP                    ; старая позиция / old position
 XRA A
 STA FACE                   ; направление (0 вправо, 8 влево) / facing (0 right, 8 left)
 JMP TL
PG2: LXI H,TXT2
 CALL PTAB                  ; Вывод списка строк: колонка, y, текст, 255 ... 0 / Print a list: column, y, text, 255 ... 0
 LXI H,HERO_S               ; Болтик: 16 поз x 4 сдвига / Boltik: 16 poses x 4 shifts
 LXI B,08D0H
 MVI D,0E0H
 CALL DRAW                  ; Сдвинутый заранее спрайт (B=x, C=y, D=плоскость) / Pre-shifted sprite (B=x, C=y, D=plane)
 LXI H,FOE_S                ; Колючка / Spiker
 LXI B,08B8H
 MVI D,80H
 CALL DRAW                  ; Сдвинутый заранее спрайт (B=x, C=y, D=плоскость) / Pre-shifted sprite (B=x, C=y, D=plane)
 LXI H,THR_S                ; Спрайт метателя / Launcher sprite
 LXI B,08A0H
 MVI D,80H
 CALL DRAW                  ; Сдвинутый заранее спрайт (B=x, C=y, D=плоскость) / Pre-shifted sprite (B=x, C=y, D=plane)
 LXI H,FLY_S                ; Спрайт дрона / Drone sprite
 LXI B,0888H
 MVI D,80H
 CALL DRAW                  ; Сдвинутый заранее спрайт (B=x, C=y, D=плоскость) / Pre-shifted sprite (B=x, C=y, D=plane)
 LXI H,BALL_S               ; Мячик / Ball
 LXI B,0870H
 MVI D,80H
 CALL DRAW                  ; Сдвинутый заранее спрайт (B=x, C=y, D=плоскость) / Pre-shifted sprite (B=x, C=y, D=plane)
 XRA A
 LXI B,0858H
 CALL GDRAW                 ; Предмет вида A в двух плоскостях / Item of kind A in two planes
 MVI A,1
 LXI B,0844H
 CALL GDRAW                 ; Предмет вида A в двух плоскостях / Item of kind A in two planes
 MVI A,2
 LXI B,0830H
 CALL GDRAW                 ; Предмет вида A в двух плоскостях / Item of kind A in two planes
 LXI H,BOXA                 ; Ящик / Crate
 LXI B,0818H
 MVI D,0A0H
 CALL STAT                  ; Неподвижная картинка 16x16 / Static 16x16 picture
 LXI H,BOXC
 LXI B,0818H
 MVI D,0C0H
 CALL STAT                  ; Неподвижная картинка 16x16 / Static 16x16 picture
TL: CALL NEWK               ; Ждать кадр, вернуть только что нажатые клавиши / Wait a frame, return newly pressed keys
 MOV B,A
 CALL RND                   ; Генератор случайных чисел / Random number generator
 MOV A,B
 ANI 1
 RNZ
 MOV A,B
 ANI 50H
 JNZ FLIP
 LDA PDIV                   ; делитель таймера страницы / page timer divider
 XRI 1
 STA PDIV                   ; делитель таймера страницы / page timer divider
 JNZ T0
 LDA PTIM                   ; таймер страницы / page timer
 DCR A
 STA PTIM                   ; таймер страницы / page timer
 JZ FLIP
T0: LDA PAGE                ; страница меню / menu page
 ORA A
 JNZ TL
 CALL TBALLS                ; Три мячика на заставке: шаг, стирание краев, отрисовка / Three title balls: step, clean, draw
 LHLD OP                    ; старая позиция / old position
 MOV B,L
 MOV C,H
 MVI D,0E0H
 CALL ERASE                 ; Стереть блок 3x16 байт / Erase a 3x16 byte block
 LDA PX                     ; X Болтика / Boltik X
 ADI 2
 CPI 242
 JC T1
 XRA A
T1: STA PX                  ; X Болтика / Boltik X
 LHLD PX                    ; X Болтика / Boltik X
 SHLD OP                    ; старая позиция / old position
 LDA TICK                   ; счетчик кадров / frame counter
 RRC
 RRC
 ANI 3
 ADI 2
 STA POSE                   ; поза / pose
 CALL DRHERO                ; Рисуем Болтика в текущей позе / Draw Boltik in the current pose
 JMP TL
FLIP: LDA PAGE              ; страница меню / menu page
 XRI 1
 STA PAGE                   ; страница меню / menu page
 JMP TSHOW

; ------------------------------------------------------------
; Начальные положения трех мячиков заставки
; Start positions of the three title balls
; ------------------------------------------------------------
TBINIT: LXI H,TBST          ; Мячики заставки: x,y,dx,dy / Title balls: x,y,dx,dy
 LXI D,TBP                  ; мячики заставки / title balls
 MVI B,12
TI1: MOV A,M
 STAX D
 INX H
 INX D
 DCR B
 JNZ TI1
 LXI H,TBO                  ; их старые позиции / their old positions
 MVI B,6
TI2: MVI M,0
 INX H
 DCR B
 JNZ TI2
 RET
; three balls on the title screen

; ------------------------------------------------------------
; Три мячика на заставке: шаг, стирание краев, отрисовка
; Three title balls: step, clean, draw
; ------------------------------------------------------------
TBALLS: LXI H,TBP           ; мячики заставки / title balls
 LXI D,TBO                  ; их старые позиции / their old positions
 MVI B,3
TB1: PUSH B
 PUSH D
 PUSH H
 LXI D,BX                   ; X мячика / ball X
 MVI B,4
TB2: MOV A,M
 STAX D
 INX H
 INX D
 DCR B
 JNZ TB2
 CALL TSTEP                 ; Шаг мячика: отскок от надписей и краев экрана / Ball step: bounce off text and screen edges
 POP H
 PUSH H
 LXI D,BX                   ; X мячика / ball X
 MVI B,4
TB3: LDAX D
 MOV M,A
 INX H
 INX D
 DCR B
 JNZ TB3
 POP H
 POP D
 PUSH D
 PUSH H
 LDA BX                     ; X мячика / ball X
 MOV B,A
 LDA BY                     ; Y мячика / ball Y
 MOV C,A
 MVI H,80H
 CALL UPD                   ; Запомнить новую позицию и убрать только лишние края / Store new position, clear only leftover edges
 LXI H,BALL_S               ; Мячик / Ball
 MVI D,80H
 CALL DRAW                  ; Сдвинутый заранее спрайт (B=x, C=y, D=плоскость) / Pre-shifted sprite (B=x, C=y, D=plane)
 POP H
 POP D
 LXI B,4
 DAD B
 INX D
 INX D
 POP B
 DCR B
 JNZ TB1
 RET
; one step: turn back if something is ahead, unless both sides are busy

; ------------------------------------------------------------
; Шаг мячика: отскок от надписей и краев экрана
; Ball step: bounce off text and screen edges
; ------------------------------------------------------------
TSTEP: LDA BDX              ; скорость X / X speed
 CALL BLKX                  ; NZ, если по горизонтали впереди занято / NZ if something is ahead horizontally
 JZ TX1
 LDA BDX                    ; скорость X / X speed
 CMA
 INR A
 CALL BLKX                  ; NZ, если по горизонтали впереди занято / NZ if something is ahead horizontally
 JNZ TX1
 LXI H,BDX                  ; скорость X / X speed
 CALL NEG
    ; screen edges are always solid
TX1: LDA BDX                ; скорость X / X speed
 ORA A
 LDA BX                     ; X мячика / ball X
 JM TX2
 CPI 240                    ; правый край / right edge
 JC TX3
 JMP TX4
TX2: ORA A
 JNZ TX3
TX4: LXI H,BDX              ; скорость X / X speed
 CALL NEG
TX3: LDA BX                 ; X мячика / ball X
 LXI H,BDX                  ; скорость X / X speed
 ADD M
 STA BX                     ; X мячика / ball X
 LDA BDY                    ; скорость Y / Y speed
 CALL BLKY
 JZ TY1
 LDA BDY                    ; скорость Y / Y speed
 CMA
 INR A
 CALL BLKY
 JNZ TY1
 LXI H,BDY                  ; скорость Y / Y speed
 CALL NEG
TY1: LDA BDY                ; скорость Y / Y speed
 ORA A
 LDA BY                     ; Y мячика / ball Y
 JM TY2
 CPI 240                    ; правый край / right edge
 JC TY3
 JMP TY4
TY2: CPI 3
 JNC TY3
TY4: LXI H,BDY              ; скорость Y / Y speed
 CALL NEG
TY3: LDA BY                 ; Y мячика / ball Y
 LXI H,BDY                  ; скорость Y / Y speed
 ADD M
 STA BY                     ; Y мячика / ball Y
 RET
; A = dx: NZ if the two pixel columns ahead are occupied

; ------------------------------------------------------------
; NZ, если по горизонтали впереди занято
; NZ if something is ahead horizontally
; ------------------------------------------------------------
BLKX: ORA A
 LDA BX                     ; X мячика / ball X
 JM BL_L
 ADI 12
 JMP BL_X
BL_L: ADI 2
BL_X: MOV B,A
 LDA BY                     ; Y мячика / ball Y
 ADI 4
 MOV C,A
 LXI D,0208H
 JMP RECT                   ; NZ, если в прямоугольнике есть точки текста или логотипа / NZ if the rectangle holds text or logo pixels
BLKY: ORA A
 LDA BY                     ; Y мячика / ball Y
 JM BL_D
 ADI 12
 JMP BL_Y
BL_D: ADI 2
BL_Y: MOV C,A
 LDA BX                     ; X мячика / ball X
 ADI 4
 MOV B,A
 LXI D,0802H
; B=x C=y D=width E=height: NZ if any pixel of text/logo planes is set

; ------------------------------------------------------------
; NZ, если в прямоугольнике есть точки текста или логотипа
; NZ if the rectangle holds text or logo pixels
; ------------------------------------------------------------
RECT: MOV A,B
 RRC
 RRC
 RRC
 ANI 1FH
 ORI 0E0H
 MOV H,A
 MOV L,C
 PUSH B
 PUSH D
 MOV A,B
 ANI 7
 INR A
 MOV B,A
 MVI A,1
RT1: RRC
 DCR B
 JNZ RT1
    ; pixel mask
 MOV C,A
    ; rows
 MOV B,E
 MOV A,H
 ANI 0DFH
    ; same column in plane C000H
 MOV D,A
 MOV E,L
RT2: LDAX D
 ORA M
 ANA C
 JNZ RT3
 INR L
 INR E
 DCR B
 JNZ RT2
RT3: POP D
 POP B
 RNZ
 INR B
 DCR D
 JNZ RECT
 RET
; таблица: колонка+E0H, y, текст, 255 ... 0 / table of: column+E0H, y, text, 255 ... 0

; ------------------------------------------------------------
; Вывод списка строк: колонка, y, текст, 255 ... 0
; Print a list: column, y, text, 255 ... 0
; ------------------------------------------------------------
PTAB: MOV A,M
 ORA A
 RZ
 MOV D,A
 INX H
 MOV E,M
 INX H
 CALL PSTR                  ; Вывод строки до байта 255 / Print string up to byte 255
 INX H
 JMP PTAB                   ; Вывод списка строк: колонка, y, текст, 255 ... 0 / Print a list: column, y, text, 255 ... 0

; ------------------------------------------------------------
; Пауза по клавише ВК
; Pause on the Enter key
; ------------------------------------------------------------
PAUSE: CALL QUIET           ; Заглушить все три канала (режим 0) / Silence all three channels (mode 0)
 LXI H,SPAUSE
 LXI D,0EDE8H
 CALL PSTR                  ; Вывод строки до байта 255 / Print string up to byte 255
 CALL PREL
P2: CALL PKEY
 JZ P2
 CALL PREL
 LXI H,SBLANK
 LXI D,0EDE8H
 JMP PSTR                   ; Вывод строки до байта 255 / Print string up to byte 255
PREL: CALL PKEY
 JNZ PREL
 RET
PKEY: EI                    ; разрешить прерывания / enable interrupts
 HLT                        ; ждать кадровое прерывание / wait for frame interrupt
 CALL RDKEY                 ; Опрос матрицы клавиатуры через ППА / Scan the keyboard matrix through the PPI
 LDA KEYS                   ; стрелки и ВК / arrows and Enter
 ANI 4
 RET

; ------------------------------------------------------------
; Вывод пяти рекордов
; Print five records
; ------------------------------------------------------------
SHOWT: LXI D,0EA88H
 LXI H,SHI
 CALL PSTR                  ; Вывод строки до байта 255 / Print string up to byte 255
 LXI H,TABLE                ; Таблица рекордов: 3 буквы, счет BCD (2 байта) / High scores: 3 letters, BCD score (2 bytes)
 LXI D,0EA74H
 MVI B,5
S1: PUSH D
 MVI C,3
S2: MOV A,M
 CALL PCH                   ; Вывод символа A в колонке D, строке E / Print glyph A at column D, line E
 INX H
 DCR C
 JNZ S2
 INR D
 INR D
 INX H
 MOV A,M
 CALL PBYTE                 ; Вывод двух BCD-цифр из A / Print two BCD digits from A
 DCX H
 MOV A,M
 CALL PBYTE                 ; Вывод двух BCD-цифр из A / Print two BCD digits from A
 MVI A,1
 CALL PCH                   ; Вывод символа A в колонке D, строке E / Print glyph A at column D, line E
 MVI A,1
 CALL PCH                   ; Вывод символа A в колонке D, строке E / Print glyph A at column D, line E
 INX H
 INX H
 POP D
 MOV A,E
 SUI 14
 MOV E,A
 DCR B
 JNZ S1
 RET

; ------------------------------------------------------------
; Прибавить A сотен очков (двоично-десятично)
; Add A hundreds to the score (BCD)
; ------------------------------------------------------------
ADDSC: MOV B,A
 LDA SCORE                  ; счет в сотнях, BCD / score in hundreds, BCD
 ADD B
 DAA                        ; десятичная коррекция / decimal adjust
 STA SCORE                  ; счет в сотнях, BCD / score in hundreds, BCD
 LDA SCORE+1                ; счет в сотнях, BCD / score in hundreds, BCD
 ACI 0
 DAA                        ; десятичная коррекция / decimal adjust
 STA SCORE+1                ; счет в сотнях, BCD / score in hundreds, BCD
SHOWSC: LXI D,0ECF4H
PSCORE: LDA SCORE+1         ; счет в сотнях, BCD / score in hundreds, BCD
 CALL PBYTE                 ; Вывод двух BCD-цифр из A / Print two BCD digits from A
 LDA SCORE                  ; счет в сотнях, BCD / score in hundreds, BCD
 CALL PBYTE                 ; Вывод двух BCD-цифр из A / Print two BCD digits from A
 MVI A,1
 CALL PCH                   ; Вывод символа A в колонке D, строке E / Print glyph A at column D, line E
 MVI A,1
 JMP PCH                    ; Вывод символа A в колонке D, строке E / Print glyph A at column D, line E

; ------------------------------------------------------------
; Вывод двух BCD-цифр из A
; Print two BCD digits from A
; ------------------------------------------------------------
PBYTE: PUSH PSW
 RRC
 RRC
 RRC
 RRC
 ANI 15
 INR A
 CALL PCH                   ; Вывод символа A в колонке D, строке E / Print glyph A at column D, line E
 POP PSW
 ANI 15
 INR A
; A=символ, D=колонка, E=y; D сдвигается вправо / A=char D=column E=y; D moves right

; ------------------------------------------------------------
; Вывод символа A в колонке D, строке E
; Print glyph A at column D, line E
; ------------------------------------------------------------
PCH: PUSH H
 PUSH B
 PUSH D
 MOV L,A
 MVI H,0
 DAD H
 DAD H
 DAD H
 LXI B,FONT                 ; Шрифт 8x8 (латиница, цифры, кириллица) / 8x8 font (Latin, digits, Cyrillic)
 DAD B
 MVI B,8
P1: MOV A,M
 STAX D
 INX H
 INR E
 DCR B
 JNZ P1
 POP D
 INR D
 POP B
 POP H
 RET

; ------------------------------------------------------------
; Вывод строки до байта 255
; Print string up to byte 255
; ------------------------------------------------------------
PSTR: MOV A,M
 CPI 255                    ; конец/нет объекта? / end / no object?
 RZ
 CALL PCH                   ; Вывод символа A в колонке D, строке E / Print glyph A at column D, line E
 INX H
 JMP PSTR                   ; Вывод строки до байта 255 / Print string up to byte 255

; ------------------------------------------------------------
; Рисуем Болтика в текущей позе
; Draw Boltik in the current pose
; ------------------------------------------------------------
DRHERO: LHLD PX             ; X Болтика / Boltik X
 SHLD OP                    ; старая позиция / old position
 MOV B,L
 MOV C,H
 PUSH B
 LXI H,HERO_S               ; Болтик: 16 поз x 4 сдвига / Boltik: 16 poses x 4 shifts
 LXI D,192
 LDA POSE                   ; поза / pose
H1: ORA A
 JZ H2
 DAD D
 DCR A
 JMP H1
H2: POP B
 MVI D,0E0H
 JMP DRAW                   ; Сдвинутый заранее спрайт (B=x, C=y, D=плоскость) / Pre-shifted sprite (B=x, C=y, D=plane)

; ------------------------------------------------------------
; Ждать кадр, СРАЗУ опросить клавиши (порт 3 = и скролл), затем звук
; Wait frame, scan keys AT ONCE (port 3 is also scroll), then sound
; ------------------------------------------------------------
SYNC: EI                    ; разрешить прерывания / enable interrupts
 HLT                        ; ждать кадровое прерывание / wait for frame interrupt
 PUSH PSW
 CALL RDKEY                 ; Опрос матрицы клавиатуры через ППА / Scan the keyboard matrix through the PPI
 POP PSW

; ------------------------------------------------------------
; Музыка: канал 0 мелодия, канал 1 бас (ВИ53)
; Music: channel 0 melody, channel 1 bass (8253)
; ------------------------------------------------------------
SOUND: PUSH PSW
 PUSH B
 PUSH D
 PUSH H
 LXI H,V1                   ; голос 1: указатель, счетчик / voice 1: pointer, counter
 CALL VOICE                 ; Один голос мелодии. A: 0 ждать, 1 пауза, 2 нота DE; CY конец / One voice. A: 0 hold, 1 rest, 2 note DE; CY end of tune
 JC SEND
 CPI 2
 JZ A2
 CPI 1
 JNZ CH2
 MVI A,30H
 OUT 8                      ; ВИ53: управляющее слово / 8253 control word
 JMP CH2
A2: MVI A,36H
 OUT 8                      ; ВИ53: управляющее слово / 8253 control word
 MOV A,E
 OUT 0BH                    ; ВИ53 канал 0 / 8253 channel 0
 MOV A,D
 OUT 0BH                    ; ВИ53 канал 0 / 8253 channel 0
CH2: LXI H,V2               ; голос 2 / voice 2
 CALL VOICE                 ; Один голос мелодии. A: 0 ждать, 1 пауза, 2 нота DE; CY конец / One voice. A: 0 hold, 1 rest, 2 note DE; CY end of tune
 JC CH3
 CPI 2
 JZ B2
 CPI 1
 JNZ CH3
 MVI A,70H
 OUT 8                      ; ВИ53: управляющее слово / 8253 control word
 JMP CH3                    ; Канал 2: эффекты (приоритет) или ударные / Channel 2: effects (priority) or drums
B2: MVI A,76H
 OUT 8                      ; ВИ53: управляющее слово / 8253 control word
 MOV A,E
 OUT 0AH                    ; ВИ53 канал 1 / 8253 channel 1
 MOV A,D
 OUT 0AH                    ; ВИ53 канал 1 / 8253 channel 1
 JMP CH3                    ; Канал 2: эффекты (приоритет) или ударные / Channel 2: effects (priority) or drums
SEND: CALL MINIT            ; Мелодию и ритм с начала / Restart tune and rhythm

; ------------------------------------------------------------
; Канал 2: эффекты (приоритет) или ударные
; Channel 2: effects (priority) or drums
; ------------------------------------------------------------
CH3: CALL DTICK             ; Ритм: новый удар каждую восьмую (11 кадров) / Rhythm: new hit every eighth (11 frames)
 LHLD SFXP                  ; текущий эффект / current effect
 MOV A,H
 ORA A
 JZ D_PLAY
    ; эффект важнее ударных / effect has priority over drums
 XCHG
 LXI H,0
 SHLD DRSEQ                 ; текущий удар / current hit
 XCHG
 MOV E,M
 INX H
 MOV D,M
 INX H
 SHLD SFXP                  ; текущий эффект / current effect
 MOV A,D
 ORA E
 JZ FXEND
 MVI A,0B6H
 OUT 8                      ; ВИ53: управляющее слово / 8253 control word
 MOV A,E
 OUT 9                      ; ВИ53 канал 2 / 8253 channel 2
 MOV A,D
 OUT 9                      ; ВИ53 канал 2 / 8253 channel 2
 JMP SRET
FXEND: LXI H,0
 SHLD SFXP                  ; текущий эффект / current effect
 MVI A,0B0H
 OUT 8                      ; ВИ53: управляющее слово / 8253 control word
SRET: POP H
 POP D
 POP B
 POP PSW
 RET

; ------------------------------------------------------------
; Очередной кадр удара барабана
; Next frame of a drum hit
; ------------------------------------------------------------
D_PLAY: LHLD DRSEQ          ; текущий удар / current hit
 MOV A,H
 ORA A
 JZ SRET
 MOV E,M
 INX H
 MOV D,M
 INX H
 SHLD DRSEQ                 ; текущий удар / current hit
 MOV A,D
 ORA E
 JZ D_END
 MOV A,D
 ORA A
 JZ D_NOISE
    ; бочка / том: падающий тон / kick / tom: falling tone
 MVI A,0B6H
 OUT 8                      ; ВИ53: управляющее слово / 8253 control word
 MOV A,E
 OUT 9                      ; ВИ53 канал 2 / 8253 channel 2
 MOV A,D
 OUT 9                      ; ВИ53 канал 2 / 8253 channel 2
 JMP SRET
D_END: LXI H,0
 SHLD DRSEQ                 ; текущий удар / current hit
 MVI A,0B0H
 OUT 8                      ; ВИ53: управляющее слово / 8253 control word
 JMP SRET
; малый / хэт: пачка случайных делителей, E = число, бит7 = хэт / snare / hat: short burst of random divisors. E = count, bit7 = hat

; ------------------------------------------------------------
; Малый и хай-хэт: пачка случайных частот
; Snare and hi-hat: burst of random pitches
; ------------------------------------------------------------
D_NOISE: MOV A,E
 ANI 127
 MOV B,A
 MOV A,E
 ANI 128
 MOV D,A
D_NZ1: LDA NSEED            ; зерно шума / noise seed
 ADD A
 JNC D_NZ2
 XRI 1DH
D_NZ2: STA NSEED            ; зерно шума / noise seed
 MOV C,A
 MVI A,0B6H
 OUT 8                      ; ВИ53: управляющее слово / 8253 control word
 MOV A,D
 ORA A
 JZ D_SN
 MOV A,C
 ORI 40H
 OUT 9                      ; ВИ53 канал 2 / 8253 channel 2
 XRA A
 OUT 9                      ; ВИ53 канал 2 / 8253 channel 2
 JMP D_NZ3
D_SN: MOV A,C
 OUT 9                      ; ВИ53 канал 2 / 8253 channel 2
 ANI 3
 INR A
 OUT 9                      ; ВИ53 канал 2 / 8253 channel 2
D_NZ3: MVI E,8
D_NZ4: DCR E
 JNZ D_NZ4
 DCR B
 JNZ D_NZ1
D_NZE: MVI A,0B0H
 OUT 8                      ; ВИ53: управляющее слово / 8253 control word
 JMP SRET
; удар каждую восьмую, рисунок на 4 такта / next drum every eighth (11 frames), 4-bar pattern

; ------------------------------------------------------------
; Ритм: новый удар каждую восьмую (11 кадров)
; Rhythm: new hit every eighth (11 frames)
; ------------------------------------------------------------
DTICK: LXI H,DRT            ; кадры до удара / frames to next hit
 DCR M
 RNZ
 LDA TEMPO                  ; кадров на восьмую / frames per eighth
 MOV M,A
 LDA DRPOS                  ; позиция в ритме / rhythm position
 MOV E,A
 MVI D,0
 INR A
 ANI 31
 STA DRPOS                  ; позиция в ритме / rhythm position
 LHLD DPAT                  ; рисунок ударных / drum pattern
 DAD D
 MOV A,M
 ADD A
 MOV E,A
 LXI H,DTAB                 ; Адреса инструментов / Instrument addresses
 DAD D
 MOV E,M
 INX H
 MOV D,M
 XCHG
 SHLD DRSEQ                 ; текущий удар / current hit
 RET
; HL = указатель и счетчик. A: 0 ждать, 1 тишина, 2 играть DE; CY конец мелодии / HL = pointer(2), frames left. A: 0 keep, 1 silence, 2 play DE. CY = end of tune

; ------------------------------------------------------------
; Один голос мелодии. A: 0 ждать, 1 пауза, 2 нота DE; CY конец
; One voice. A: 0 hold, 1 rest, 2 note DE; CY end of tune
; ------------------------------------------------------------
VOICE: INX H
 INX H
 DCR M
 JZ VNEXT
 MOV A,M
 CPI 1
 MVI A,1
 RZ
 XRA A
 RET
VNEXT: PUSH H
 DCX H
 MOV D,M
 DCX H
 MOV E,M
 LDAX D
 CPI 255                    ; конец/нет объекта? / end / no object?
 JZ VEND
 MOV B,A
 INX D
 LDAX D
 MOV C,A
 INX D
 MOV M,E
 INX H
 MOV M,D
 POP H
 MOV M,C
 MOV A,B
 ORA A
 MVI A,1
 RZ
 MOV L,B
 MVI H,0
 DAD H
 LXI D,NOTES                ; Делители таймера для нот (1.5 МГц / частота) / Timer divisors for notes (1.5 MHz / frequency)
 DAD D
 MOV E,M
 INX H
 MOV D,M
 MVI A,2
 ORA A
 RET
VEND: POP H
 STC
 RET

; ------------------------------------------------------------
; Мелодию и ритм с начала
; Restart tune and rhythm
; ------------------------------------------------------------
MINIT: MVI A,1
 STA DRT                    ; кадры до удара / frames to next hit
 STA NSEED                  ; зерно шума / noise seed
 XRA A
 STA DRPOS                  ; позиция в ритме / rhythm position
 LXI H,0
 SHLD DRSEQ                 ; текущий удар / current hit
 LDA TRACK                  ; номер темы / theme number
 ADD A
 ADD A
 ADD A
 MOV E,A
 MVI D,0
 LXI H,TRACKS               ; Таблица тем по 8 байт: мелодия, бас, ударные, темп / Theme table, 8 bytes each: melody, bass, drums, tempo
 DAD D
 MOV E,M
 INX H
 MOV D,M
 INX H
 XCHG
 SHLD V1                    ; голос 1: указатель, счетчик / voice 1: pointer, counter
 XCHG
 MOV E,M
 INX H
 MOV D,M
 INX H
 XCHG
 SHLD V2                    ; голос 2 / voice 2
 XCHG
 MOV E,M
 INX H
 MOV D,M
 INX H
 XCHG
 SHLD DPAT                  ; рисунок ударных / drum pattern
 XCHG
 MOV A,M
 STA TEMPO                  ; кадров на восьмую / frames per eighth
 MVI A,1
 STA V1+2                   ; голос 1: указатель, счетчик / voice 1: pointer, counter
 STA V2+2                   ; голос 2 / voice 2
 RET

; ------------------------------------------------------------
; Заглушить все три канала (режим 0)
; Silence all three channels (mode 0)
; ------------------------------------------------------------
QUIET: MVI A,30H
 OUT 8                      ; ВИ53: управляющее слово / 8253 control word
 MVI A,70H
 OUT 8                      ; ВИ53: управляющее слово / 8253 control word
 MVI A,0B0H
 OUT 8                      ; ВИ53: управляющее слово / 8253 control word
 RET

; ------------------------------------------------------------
; Запись 16 цветов палитры по HL (конец таблицы)
; Load 16 palette colours from HL (table end)
; ------------------------------------------------------------
SETPAL: EI                  ; разрешить прерывания / enable interrupts
 HLT                        ; ждать кадровое прерывание / wait for frame interrupt
 MVI A,88H
 OUT 0                      ; управление ППА / PPI control
 MVI C,15
PAL: MOV A,C
 OUT 2                      ; порт B: рамка / клавиши / port B: border / keys
 MOV A,M
 OUT 0CH                    ; запись палитры / palette write
 XTHL                       ; задержка для палитры / delay for palette
 XTHL                       ; задержка для палитры / delay for palette
 XTHL                       ; задержка для палитры / delay for palette
 XTHL                       ; задержка для палитры / delay for palette
 DCX H
 OUT 0CH                    ; запись палитры / palette write
 DCR C
 OUT 0CH                    ; запись палитры / palette write
 JP PAL
 CALL VIDEO                 ; Режим портов для видео: рамка и скролл / Restore video ports: border and scroll
 RET

; ------------------------------------------------------------
; Танец после уровня
; Dance after a level
; ------------------------------------------------------------
DANCE: CALL CLS             ; Очистка экрана 8000h-FFFFh / Clear screen 8000h-FFFFh
 LXI H,SDONE
 LXI D,0E8C0H
 CALL PSTR                  ; Вывод строки до байта 255 / Print string up to byte 255
 XRA A
 STA DSTEP                  ; шаг танца / dance step
DA1: LDA DSTEP              ; шаг танца / dance step
 ANI 3
 CALL DPOSE
 MVI D,0E6H
 CALL BIG                   ; Крупная фигура 32x32 в колонке D / Big 32x32 figure at column D
 LDA DSTEP                  ; шаг танца / dance step
 ADI 1
 ANI 3
 CALL DPOSE
 MVI D,0EEH
 CALL BIG                   ; Крупная фигура 32x32 в колонке D / Big 32x32 figure at column D
 LDA DSTEP                  ; шаг танца / dance step
 ADI 2
 ANI 3
 CALL DPOSE
 MVI D,0F6H
 CALL BIG                   ; Крупная фигура 32x32 в колонке D / Big 32x32 figure at column D
 MVI B,10
DA2: CALL NEWK              ; Ждать кадр, вернуть только что нажатые клавиши / Wait a frame, return newly pressed keys
 DCR B
 JNZ DA2
 LDA DSTEP                  ; шаг танца / dance step
 INR A
 STA DSTEP                  ; шаг танца / dance step
 CPI 18
 JNZ DA1
 RET
; HL = DANCE_S + A*128 / HL = DANCE_S + A*128
DPOSE: LXI H,DANCE_S        ; Кадры танца 32x32 / 32x32 dance frames
 LXI D,128
DP1: ORA A
 RZ
 DAD D
 DCR A
 JMP DP1
; 32x32 picture at column D, y=96

; ------------------------------------------------------------
; Крупная фигура 32x32 в колонке D
; Big 32x32 figure at column D
; ------------------------------------------------------------
BIG: MVI E,96
 MVI C,4
 PUSH D
 CALL BLIT                  ; Копирование C колонок по 16 байт / Copy C columns of 16 bytes
 POP D
 MVI E,112
 MVI C,4
 JMP BLIT                   ; Копирование C колонок по 16 байт / Copy C columns of 16 bytes

; ------------------------------------------------------------
; Распаковка большой призовой картинки (RLE) в видеопамять
; Unpack the big prize picture (RLE) into video RAM
; ------------------------------------------------------------
PRIZE: CALL CLS             ; Очистка экрана 8000h-FFFFh / Clear screen 8000h-FFFFh
 LXI H,PPAL+15
 CALL SETPAL                ; Запись 16 цветов палитры по HL (конец таблицы) / Load 16 palette colours from HL (table end)
 LXI H,PIC                  ; Призовая картинка, RLE: счетчик, байт ... 0 / Prize picture, RLE: count, byte ... 0
 LXI D,8000H
UN1: MOV A,M
 ORA A
 JZ UN3
 MOV B,A
 INX H
 MOV C,M
 INX H
UN2: MOV A,C
 STAX D
 INX D
 DCR B
 JNZ UN2
 JMP UN1
UN3: MVI B,100
UN4: CALL NEWK              ; Ждать кадр, вернуть только что нажатые клавиши / Wait a frame, return newly pressed keys
 DCR B
 JNZ UN4
UN5: CALL NEWK              ; Ждать кадр, вернуть только что нажатые клавиши / Wait a frame, return newly pressed keys
 ANI 1
 JZ UN5
 CALL CLS                   ; Очистка экрана 8000h-FFFFh / Clear screen 8000h-FFFFh
 LXI H,PALT+15
 JMP SETPAL                 ; Запись 16 цветов палитры по HL (конец таблицы) / Load 16 palette colours from HL (table end)
; картинка за каждый десятый уровень / a picture for every tenth level

; ------------------------------------------------------------
; Картинка за каждый десятый уровень
; Picture for every tenth level
; ------------------------------------------------------------
AWARD: LDA LEVEL            ; номер уровня 0-71 / level 0-71
 MVI B,0
AW1: SUI 10
 JZ AW2
 RC
 INR B
 JMP AW1
AW2: MOV A,B
 STA AIDX                   ; номер картинки / picture index
 ADI 10
 STA TRACK                  ; номер темы / theme number
 PUSH B
 CALL MINIT                 ; Мелодию и ритм с начала / Restart tune and rhythm
 CALL CLS                   ; Очистка экрана 8000h-FFFFh / Clear screen 8000h-FFFFh
 LXI H,PPAL+15
 CALL SETPAL                ; Запись 16 цветов палитры по HL (конец таблицы) / Load 16 palette colours from HL (table end)
 POP B
 MOV A,B
 ADD A
 MOV E,A
 MVI D,0
 LXI H,SCENES               ; Адреса картинок / Picture addresses
 DAD D
 MOV E,M
 INX H
 MOV D,M
 XCHG
 CALL RECTS                 ; Рисует прямоугольники: колонка,y,ширина,высота,цвет ... 255 / Draw rectangles: col,y,width,height,colour ... 255
    ; текст идет после прямоугольников / text follows the rectangles
 CALL PTAB                  ; Вывод списка строк: колонка, y, текст, 255 ... 0 / Print a list: column, y, text, 255 ... 0
 LXI H,DANCE_S+128
 MVI D,0EEH
 CALL LOWBIG                ; Крупная фигура внизу экрана / Big figure near the bottom
 XRA A
 STA AFR                    ; кадр анимации / animation frame
 STA ARDY                   ; можно выходить / exit allowed
AW3: CALL NEWK              ; Ждать кадр, вернуть только что нажатые клавиши / Wait a frame, return newly pressed keys
 ANI 1
 JZ AW4
 LDA ARDY                   ; можно выходить / exit allowed
 ORA A
 JNZ AW5
AW4: LDA AFR                ; кадр анимации / animation frame
 INR A
 STA AFR                    ; кадр анимации / animation frame
 CPI 100
 JNZ AW6
 STA ARDY                   ; можно выходить / exit allowed
AW6: LDA AFR                ; кадр анимации / animation frame
 ANI 15
 CZ ANIM                    ; Следующий кадр анимации картинки и танцующий Болтик / Next animation frame of a picture, plus dancing Boltik
 JMP AW3
AW5:
 CALL CLS                   ; Очистка экрана 8000h-FFFFh / Clear screen 8000h-FFFFh
 LXI H,PALT+15
 JMP SETPAL                 ; Запись 16 цветов палитры по HL (конец таблицы) / Load 16 palette colours from HL (table end)
; next animation frame of the current picture

; ------------------------------------------------------------
; Следующий кадр анимации картинки и танцующий Болтик
; Next animation frame of a picture, plus dancing Boltik
; ------------------------------------------------------------
ANIM: LDA AIDX              ; номер картинки / picture index
 ADD A
 MOV E,A
 LDA AFR                    ; кадр анимации / animation frame
 ANI 16
 JZ AN1
 INR E
AN1: MOV A,E
 ADD A
 MOV E,A
 MVI D,0
 LXI H,ANIMS                ; Адреса кадров: два на картинку / Frame addresses: two per picture
 DAD D
 MOV E,M
 INX H
 MOV D,M
 XCHG
 CALL RECTS                 ; Рисует прямоугольники: колонка,y,ширина,высота,цвет ... 255 / Draw rectangles: col,y,width,height,colour ... 255
 LDA AFR                    ; кадр анимации / animation frame
 RRC
 RRC
 RRC
 RRC
 ANI 3
 CALL DPOSE
 MVI D,0EEH
 JMP LOWBIG                 ; Крупная фигура внизу экрана / Big figure near the bottom
; level music: tier = most dangerous living enemy, variant = level mod 3

; ------------------------------------------------------------
; Тема уровня: опасность = самый грозный враг (0-2), вариант = уровень mod 3
; Level theme: danger = scariest living enemy (0-2), variant = level mod 3
; ------------------------------------------------------------
MUSLV: MVI B,0
 MVI C,6
 LXI H,FOES+1               ; 6 врагов по 5 байт / 6 enemies, 5 bytes each
 LXI D,ETYPE                ; типы врагов: 0 колючка,1 метатель,2 дрон / enemy types: 0 spiker,1 launcher,2 drone
MU1: MOV A,M
 CPI 255                    ; конец/нет объекта? / end / no object?
 JZ MU2
 LDAX D
 CMP B
 JC MU2
 MOV B,A
MU2: INX H
 INX H
 INX H
 INX H
 INX H
 INX D
 DCR C
 JNZ MU1
 LDA LEVEL                  ; номер уровня 0-71 / level 0-71
MU3: SUI 3
 JNC MU3
 ADI 3
 INR A
 MOV C,A
 MOV A,B
 ADD A
 ADD B
 ADD C
 LXI H,TRACK                ; номер темы / theme number
 CMP M
 RZ
 MOV M,A
 JMP MINIT                  ; Мелодию и ритм с начала / Restart tune and rhythm
; список: колонка,y,ширина,высота,цвет ... 255 / list of col,y,width,height,colour ... 255 ; leaves HL after the 255

; ------------------------------------------------------------
; Рисует прямоугольники: колонка,y,ширина,высота,цвет ... 255
; Draw rectangles: col,y,width,height,colour ... 255
; ------------------------------------------------------------
RECTS: MOV A,M
 INX H
 CPI 255                    ; конец/нет объекта? / end / no object?
 RZ
 STA RC                     ; прямоугольник: колонка / rectangle column
 MOV A,M
 STA RY                     ; прямоугольник: y / rectangle y
 INX H
 MOV A,M
 STA RW                     ; ширина / width
 INX H
 MOV A,M
 STA RH                     ; высота / height
 INX H
 MOV A,M
 STA RK                     ; цвет / colour
 INX H
 PUSH H
 MVI A,0E0H
    ; начало плоскости / plane base
RP: STA RP_B                ; плоскость / plane
 LDA RK                     ; цвет / colour
 RRC
 STA RK                     ; цвет / colour
 SBB A
    ; байт заливки / fill byte
 MOV C,A
 LDA RC                     ; прямоугольник: колонка / rectangle column
 MOV D,A
 LDA RP_B                   ; плоскость / plane
 ORA D
 MOV D,A
 LDA RW                     ; ширина / width
 MOV B,A
RCOL: LDA RY                ; прямоугольник: y / rectangle y
 MOV E,A
 LDA RH                     ; высота / height
 MOV L,A
 MOV A,C
RROW: STAX D
 INR E
 DCR L
 JNZ RROW
 INR D
 DCR B
 JNZ RCOL
 LDA RP_B                   ; плоскость / plane
 SUI 20H
 CPI 60H
 JNZ RP
 POP H
 JMP RECTS                  ; Рисует прямоугольники: колонка,y,ширина,высота,цвет ... 255 / Draw rectangles: col,y,width,height,colour ... 255
; 32x32 frame at column D, y=24

; ------------------------------------------------------------
; Крупная фигура внизу экрана
; Big figure near the bottom
; ------------------------------------------------------------
LOWBIG: MVI E,24
 MVI C,4
 PUSH D
 CALL BLIT                  ; Копирование C колонок по 16 байт / Copy C columns of 16 bytes
 POP D
 MVI E,40
 MVI C,4
 JMP BLIT                   ; Копирование C колонок по 16 байт / Copy C columns of 16 bytes
; все танцуют до нажатия пробела / all characters dance until SPACE

; ------------------------------------------------------------
; Финал: танец всех персонажей и поздравление
; Finale: all characters dance, congratulations
; ------------------------------------------------------------
PARTY: MVI A,17
 STA TRACK                  ; номер темы / theme number
 CALL MINIT                 ; Мелодию и ритм с начала / Restart tune and rhythm
 CALL CLS                   ; Очистка экрана 8000h-FFFFh / Clear screen 8000h-FFFFh
 LXI H,TXTP                 ; Тексты поздравления / Congratulation texts
 CALL PTAB                  ; Вывод списка строк: колонка, y, текст, 255 ... 0 / Print a list: column, y, text, 255 ... 0
 XRA A
 STA LIVES                  ; жизни / lives
 LXI B,0670H
 CALL GDRAW                 ; Предмет вида A в двух плоскостях / Item of kind A in two planes
 MVI A,1
 LXI B,0E670H
 CALL GDRAW                 ; Предмет вида A в двух плоскостях / Item of kind A in two planes
 MVI A,2
 LXI B,7670H
 CALL GDRAW                 ; Предмет вида A в двух плоскостях / Item of kind A in two planes
 XRA A
 STA DSTEP                  ; шаг танца / dance step
PT1: LDA DSTEP              ; шаг танца / dance step
 ANI 3
 CALL DPOSE
 MVI D,0E4H
 CALL LOWBIG                ; Крупная фигура внизу экрана / Big figure near the bottom
 LDA DSTEP                  ; шаг танца / dance step
 INR A
 ANI 3
 CALL DPOSE
 MVI D,0EEH
 CALL LOWBIG                ; Крупная фигура внизу экрана / Big figure near the bottom
 LDA DSTEP                  ; шаг танца / dance step
 ADI 2
 ANI 3
 CALL DPOSE
 MVI D,0F8H
 CALL LOWBIG                ; Крупная фигура внизу экрана / Big figure near the bottom
 MVI B,30H
 LXI D,OE                   ; старые позиции врагов / old enemy positions
 CALL HOP
 LXI H,FOE_S                ; Колючка / Spiker
 CALL PUT
 MVI B,68H
 LXI D,OE+2                 ; старые позиции врагов / old enemy positions
 CALL HOP
 LXI H,THR_S                ; Спрайт метателя / Launcher sprite
 CALL PUT
 MVI B,0A0H
 LXI D,OE+4                 ; старые позиции врагов / old enemy positions
 CALL HOP
 LXI H,FLY_S                ; Спрайт дрона / Drone sprite
 CALL PUT
 MVI B,0D0H
 LXI D,OE+6                 ; старые позиции врагов / old enemy positions
 CALL HOP
 LXI H,BALL_S               ; Мячик / Ball
 CALL PUT
 MVI B,8
PT2: CALL NEWK              ; Ждать кадр, вернуть только что нажатые клавиши / Wait a frame, return newly pressed keys
 ANI 1
 JZ PT3
 LDA DSTEP                  ; шаг танца / dance step
 CPI 25
 RNC
PT3: DCR B
 JNZ PT2
 LDA DSTEP                  ; шаг танца / dance step
 INR A
 CPI 200
 JC PT4
 MVI A,100
PT4: STA DSTEP              ; шаг танца / dance step
 JMP PT1
; B=x, DE=старая позиция -> C = y с подпрыгиванием / B=x DE=old position -> C = hopping y, old remains cleaned
HOP: LDA DSTEP              ; шаг танца / dance step
 ADD E
 RRC
 ANI 3
 ADD A
 ADD A
 ADD A
 ADI 128
 MOV C,A
 MVI H,80H
 JMP UPD                    ; Запомнить новую позицию и убрать только лишние края / Store new position, clear only leftover edges
PUT: MVI D,80H
 JMP DRAW                   ; Сдвинутый заранее спрайт (B=x, C=y, D=плоскость) / Pre-shifted sprite (B=x, C=y, D=plane)

; ------------------------------------------------------------
; Опрос матрицы клавиатуры через ППА
; Scan the keyboard matrix through the PPI
; ------------------------------------------------------------
RDKEY: MVI A,8AH
 OUT 0                      ; управление ППА / PPI control
 MVI A,0FEH
 OUT 3                      ; порт A: скролл / строки клавиш / port A: scroll / key rows
 IN 2                       ; порт B: рамка / клавиши / port B: border / keys
 CMA
 STA KEYS                   ; стрелки и ВК / arrows and Enter
 MVI A,7FH
 OUT 3                      ; порт A: скролл / строки клавиш / port A: scroll / key rows
 IN 2                       ; порт B: рамка / клавиши / port B: border / keys
 CMA
 ANI 80H
 STA SPACE                  ; пробел / space bar
 JMP VIDEO                  ; Режим портов для видео: рамка и скролл / Restore video ports: border and scroll
; новые нажатия: бит0 пробел, 10H влево, 20H вверх, 40H вправо, 80H вниз / newly pressed keys: bit0 space, 10H left, 20H up, 40H right, 80H down

; ------------------------------------------------------------
; Ждать кадр, вернуть только что нажатые клавиши
; Wait a frame, return newly pressed keys
; ------------------------------------------------------------
NEWK: PUSH B
 CALL SYNC                  ; Ждать кадр, СРАЗУ опросить клавиши (порт 3 = и скролл), затем звук / Wait frame, scan keys AT ONCE (port 3 is also scroll), then sound
 LDA KEYS                   ; стрелки и ВК / arrows and Enter
 ANI 0F0H
 MOV B,A
 LDA SPACE                  ; пробел / space bar
 RLC
 ORA B
 MOV B,A
 LDA PREV                   ; прошлые клавиши / previous keys
 CMA
 ANA B
 MOV C,A
 MOV A,B
 STA PREV                   ; прошлые клавиши / previous keys
 MOV A,C
 ORA A
 POP B
 RET
; рамка цвета A на полсекунды / border = palette index A for half a second

; ------------------------------------------------------------
; Вспышка рамки на полсекунды
; Flash the border for half a second
; ------------------------------------------------------------
FLASH: ANI 15
 ORI 1
 STA BORDER                 ; цвет рамки / border colour
 OUT 2                      ; порт B: рамка / клавиши / port B: border / keys
 MVI C,25
FL1: CALL SYNC              ; Ждать кадр, СРАЗУ опросить клавиши (порт 3 = и скролл), затем звук / Wait frame, scan keys AT ONCE (port 3 is also scroll), then sound
 DCR C
 JNZ FL1
 XRA A
 STA BORDER                 ; цвет рамки / border colour
 OUT 2                      ; порт B: рамка / клавиши / port B: border / keys
 RET

; ------------------------------------------------------------
; Режим портов для видео: рамка и скролл
; Restore video ports: border and scroll
; ------------------------------------------------------------
VIDEO: MVI A,88H
 OUT 0                      ; управление ППА / PPI control
 LDA BORDER                 ; цвет рамки / border colour
 OUT 2                      ; порт B: рамка / клавиши / port B: border / keys
 MVI A,0FFH
 OUT 3                      ; порт A: скролл / строки клавиш / port A: scroll / key rows
 RET

; ------------------------------------------------------------
; Очистка экрана 8000h-FFFFh
; Clear screen 8000h-FFFFh
; ------------------------------------------------------------
CLS: CALL QUIET             ; Заглушить все три канала (режим 0) / Silence all three channels (mode 0)
 LXI H,8000H
CL1: MVI M,0
 INX H
 MOV A,H
 ORA L
 JNZ CL1
 RET
; NZ, если прямо под ногами платформа / NZ if a platform is right under the player's feet

; ------------------------------------------------------------
; NZ, если под ногами платформа
; NZ if a platform is under the feet
; ------------------------------------------------------------
GROUND: LDA PY              ; Y Болтика (снизу) / Boltik Y (from bottom)
 MOV C,A
 ANI 15
 JNZ NOG
 MOV A,C
 RRC
 RRC
 RRC
 RRC
 ANI 15
 DCR A
 MOV C,A
 PUSH B
 LDA PX                     ; X Болтика / Boltik X
 ADI 3
 MOV B,A
 CALL SOLID                 ; NZ, если на карте платформа в точке x=B, ряд C / NZ if the map has a platform at x=B, row C
 JNZ GR1
 LDA PX                     ; X Болтика / Boltik X
 ADI 12
 MOV B,A
 CALL SOLID                 ; NZ, если на карте платформа в точке x=B, ряд C / NZ if the map has a platform at x=B, row C
GR1: POP B
 RET
NOG: XRA A
 RET
; NZ, если на карте платформа: x=B, ряд C / NZ if map has platform at pixel x=B, tile row C

; ------------------------------------------------------------
; NZ, если на карте платформа в точке x=B, ряд C
; NZ if the map has a platform at x=B, row C
; ------------------------------------------------------------
SOLID: PUSH H
 PUSH D
 LHLD MAP                   ; адрес карты / map address
 MOV E,C
 MVI D,0
 DAD D
 DAD D
 MOV A,B
 ORA A
 JP SL1
 INX H
SL1: RRC
 RRC
 RRC
 RRC
 ANI 7
 MOV E,A
 MVI A,80H
 INR E
SL2: DCR E
 JZ SL3
 RRC
 JMP SL2
SL3: ANA M
 POP D
 POP H
 RET

; ------------------------------------------------------------
; Стирание по старой позиции
; Erase at an old position
; ------------------------------------------------------------
EOLD: MOV B,M
 INX H
 MOV C,M
 MVI D,80H
 JMP ERASE                  ; Стереть блок 3x16 байт / Erase a 3x16 byte block
; HL -> враг, DE -> старая позиция / HL -> enemy, DE -> old position

; ------------------------------------------------------------
; Отрисовка врага по его типу
; Draw an enemy by its type
; ------------------------------------------------------------
EDRAW: MOV B,M
 INX H
 MOV C,M
 MOV A,C
 CPI 255                    ; конец/нет объекта? / end / no object?
 JNZ K_E1
 MVI C,0
K_E1: MVI H,80H
 CALL UPD                   ; Запомнить новую позицию и убрать только лишние края / Store new position, clear only leftover edges
 RZ
 LXI H,FOE_S                ; Колючка / Spiker
 LDA ETV                    ; тип рисуемого врага / type being drawn
 ORA A
 JZ K_E2
 LXI H,THR_S                ; Спрайт метателя / Launcher sprite
 DCR A
 JZ K_E2
 LXI H,FLY_S                ; Спрайт дрона / Drone sprite
K_E2: MVI D,80H
 JMP DRAW                   ; Сдвинутый заранее спрайт (B=x, C=y, D=плоскость) / Pre-shifted sprite (B=x, C=y, D=plane)

; ------------------------------------------------------------
; Обновление Болтика без мерцания
; Flicker-free update of Boltik
; ------------------------------------------------------------
PUPD: LHLD PX               ; X Болтика / Boltik X
 MOV B,L
 MOV C,H
 LXI D,OP                   ; старая позиция / old position
 MVI H,0E0H
 CALL UPD                   ; Запомнить новую позицию и убрать только лишние края / Store new position, clear only leftover edges
 JMP DRHERO                 ; Рисуем Болтика в текущей позе / Draw Boltik in the current pose
; B,C=новая позиция (C=0 нет), DE -> старая, H=плоскость / B,C=new position (C=0 none), DE -> old position, H=plane
; стирается только то, что не закроет новый спрайт / clears only what the new picture will not cover

; ------------------------------------------------------------
; Запомнить новую позицию и убрать только лишние края
; Store new position, clear only leftover edges
; ------------------------------------------------------------
UPD: PUSH B
 MOV A,H
 STA PLANE                  ; плоскость для CLEAN / plane for CLEAN
 LDAX D
 MOV L,A
 MOV A,B
 STAX D
 INX D
 LDAX D
 MOV H,A
 MOV A,C
 STAX D
 MOV D,B
 MOV E,C
 MOV B,L
 MOV C,H
 CALL CLEAN                 ; Стереть то, что не перекроет новый спрайт (B,C старая, D,E новая) / Clear what the new sprite will not cover (B,C old, D,E new)
 POP B
 MOV A,C
 ORA A
 RET
; B,C=старая, D,E=новая / B,C=old  D,E=new

; ------------------------------------------------------------
; Стереть то, что не перекроет новый спрайт (B,C старая, D,E новая)
; Clear what the new sprite will not cover (B,C old, D,E new)
; ------------------------------------------------------------
CLEAN: MOV A,C
 ORA A
 RZ
    ; строки для стирания в общей колонке / rows to clear in a shared column
 MVI L,0
    ; первая такая строка / first such row
 MOV H,C
 MOV A,E
 ORA A
 JZ K_GONE
 SUB C
 JZ K_COL
 JC K_DOWN
 CPI 16
 JC K_UP
 MVI A,16
K_UP: MOV L,A
 JMP K_COL
K_DOWN: CMA
 INR A
 CPI 16
 JC K_D1
 MVI A,16
K_D1: MOV L,A
 MOV A,C
 ADI 16
 SUB L
 MOV H,A
K_COL: MOV A,D
 RRC
 RRC
 RRC
 ANI 1FH
 JMP K_GO
K_GONE: MVI A,100
K_GO: STA NCOL              ; новая колонка / new column
 MOV A,L
 STA CNT                    ; число строк / row count
 MOV A,H
 STA CST                    ; первая строка / first row
 MOV A,B
 RRC
 RRC
 RRC
 ANI 1FH
    ; колонка / column
 MOV D,A
 MVI B,3
K_LOOP: LDA NCOL            ; новая колонка / new column
 MOV E,A
 MOV A,D
 SUB E
 CPI 3
 JC K_SHARE
 MOV E,C
 MVI L,16
 JMP K_FILL
K_SHARE: LDA CST            ; первая строка / first row
 MOV E,A
 LDA CNT                    ; число строк / row count
 MOV L,A
 ORA A
 JZ K_NEXT
K_FILL: PUSH D
 LDA PLANE                  ; плоскость для CLEAN / plane for CLEAN
 ORA D
 MOV D,A
 XRA A
K_F1: STAX D
 INR E
 DCR L
 JNZ K_F1
 POP D
K_NEXT: INR D
 MOV A,D
 CPI 32
 RZ
 DCR B
 JNZ K_LOOP
 RET
; B=x, C=y, D=плоскость / B=x C=y D=plane

; ------------------------------------------------------------
; Адрес экрана: D=плоскость+x/8, E=y
; Screen address: D=plane+x/8, E=y
; ------------------------------------------------------------
ADDR: MOV A,B
 RRC
 RRC
 RRC
 ANI 1FH
 ORA D
 MOV D,A
 MOV E,C
 RET

; ------------------------------------------------------------
; Стереть блок 3x16 байт
; Erase a 3x16 byte block
; ------------------------------------------------------------
ERASE: PUSH B
 CALL ADDR                  ; Адрес экрана: D=плоскость+x/8, E=y / Screen address: D=plane+x/8, E=y
 MVI C,3
ER1: MVI B,16
 PUSH D
 XRA A
ER2: STAX D
 INR E
 DCR B
 JNZ ER2
 POP D
 INR D
 MOV A,D
 ANI 1FH
 JZ ER3
 DCR C
 JNZ ER1
ER3: POP B
 RET

; ------------------------------------------------------------
; Типы врагов, снаряды, ящик, виды предметов для уровня
; Enemy types, shots, crate, item kinds for the level
; ------------------------------------------------------------
INIT2: MVI A,255
 STA FOES+21                ; 6 врагов по 5 байт / 6 enemies, 5 bytes each
 STA FOES+26                ; 6 врагов по 5 байт / 6 enemies, 5 bytes each
 XRA A
 STA CY                     ; ящик Y (0 нет) / crate Y (0 none)
 MVI A,150
 STA CTIM                   ; таймер ящика / crate timer
 MVI A,3
 STA CLEFT                  ; ящиков осталось / crates left
 LXI H,SHOTS                ; 3 снаряда по 5 байт / 3 shots, 5 bytes each
 MVI B,15
I1: MVI M,0
 INX H
 DCR B
 JNZ I1
; типы врагов, задержка выстрела, виды предметов / enemy kinds and first shot delay, random crystal kinds
 MVI C,0
 LXI H,ETYPE                ; типы врагов: 0 колючка,1 метатель,2 дрон / enemy types: 0 spiker,1 launcher,2 drone
 LXI D,ETIM                 ; таймеры стрельбы / shot timers
I2: LDA LEVEL               ; номер уровня 0-71 / level 0-71
 CPI 3
 MVI A,0
 JC I4
 LDA LEVEL                  ; номер уровня 0-71 / level 0-71
 ADD C
I3: SUI 3
 JNC I3
 ADI 3
I4: MOV M,A
 MVI A,120
 STAX D
 INX H
 INX D
 INR C
 MOV A,C
 CPI 6
 JNZ I2
; дроны висят над платформой / flying drones hover above their platform
 LXI H,ETYPE                ; типы врагов: 0 колючка,1 метатель,2 дрон / enemy types: 0 spiker,1 launcher,2 drone
 LXI D,FOES+1               ; 6 врагов по 5 байт / 6 enemies, 5 bytes each
 MVI B,4
I5: MOV A,M
 CPI 2
 JNZ I6
 LDAX D
 CPI 255                    ; конец/нет объекта? / end / no object?
 JZ I6
 ADI 20
 STAX D
I6: INX H
 MOV A,E
 ADI 5
 MOV E,A
 MOV A,D
 ACI 0
 MOV D,A
 DCR B
 JNZ I5
 LXI H,KIND                 ; виды предметов / item kinds
 MVI B,5
I7: CALL RND                ; Генератор случайных чисел / Random number generator
 RLC
 RLC
 ANI 3
 JNZ I8
 INR A
I8: DCR A
 MOV M,A
 INX H
 DCR B
 JNZ I7
 RET

; ------------------------------------------------------------
; Генератор случайных чисел
; Random number generator
; ------------------------------------------------------------
RND: PUSH B
 LDA SEED                   ; зерно случайных чисел / random seed
 MOV B,A
 ADD A
 ADD A
 ADD B
 ADI 17
 STA SEED                   ; зерно случайных чисел / random seed
 POP B
 RET
; неподвижная картинка 16x16 / static 16x16 picture: HL=data B=x C=y D=plane

; ------------------------------------------------------------
; Неподвижная картинка 16x16
; Static 16x16 picture
; ------------------------------------------------------------
STAT: CALL ADDR             ; Адрес экрана: D=плоскость+x/8, E=y / Screen address: D=plane+x/8, E=y
 MVI C,2
 JMP BLIT                   ; Копирование C колонок по 16 байт / Copy C columns of 16 bytes
; A=вид, B=x, C=y / A=kind, B=x C=y

; ------------------------------------------------------------
; Предмет вида A в двух плоскостях
; Item of kind A in two planes
; ------------------------------------------------------------
GDRAW: ADD A
 ADD A
 ADD A
 ADD A
 ADD A
 MOV E,A
 MVI D,0
 LXI H,GEMA                 ; Предметы, плоскость A000h / Items, plane A000h
 DAD D
 PUSH D
 PUSH B
 MVI D,0A0H
 CALL STAT                  ; Неподвижная картинка 16x16 / Static 16x16 picture
 POP B
 POP D
 LXI H,GEMC                 ; Предметы, плоскость C000h / Items, plane C000h
 DAD D
 PUSH B
 MVI D,0C0H
 CALL STAT                  ; Неподвижная картинка 16x16 / Static 16x16 picture
 POP B
 RET
; стереть клетку в двух плоскостях / clear a static cell in both planes

; ------------------------------------------------------------
; Стереть предмет
; Erase an item
; ------------------------------------------------------------
GCLR: PUSH B
 LXI H,ZERO                 ; Пустая картинка для стирания / Blank picture for erasing
 MVI D,0A0H
 CALL STAT                  ; Неподвижная картинка 16x16 / Static 16x16 picture
 POP B
 PUSH B
 LXI H,ZERO                 ; Пустая картинка для стирания / Blank picture for erasing
 MVI D,0C0H
 CALL STAT                  ; Неподвижная картинка 16x16 / Static 16x16 picture
 POP B
 RET
; HL -> снаряд, DE -> старая позиция / HL -> shot, DE -> old position

; ------------------------------------------------------------
; Отрисовка снаряда: мячик или капля
; Draw a shot: ball or drop
; ------------------------------------------------------------
SDRAW: MOV B,M
 INX H
 MOV C,M
 INX H
 MOV A,M
 STA SDX                    ; dx снаряда / shot dx
 MVI H,80H
 CALL UPD                   ; Запомнить новую позицию и убрать только лишние края / Store new position, clear only leftover edges
 RZ
 LDA SDX                    ; dx снаряда / shot dx
 ORA A
 LXI H,BALL_S               ; Мячик / Ball
 JNZ K_S1
 LXI H,DROP_S               ; Капля дрона / Drone drop
K_S1: MVI D,80H
 JMP DRAW                   ; Сдвинутый заранее спрайт (B=x, C=y, D=плоскость) / Pre-shifted sprite (B=x, C=y, D=plane)
; капля (dx=0) падает, мячик отскакивает / drop (dx=0) falls; ball (dx<>0) bounces off walls and platforms

; ------------------------------------------------------------
; Движение снаряда и попадание в Болтика (x,y,dx,dy,время)
; Move a shot and test hit (x,y,dx,dy,life)
; ------------------------------------------------------------
SHOT: PUSH H
 LXI D,SH                   ; рабочая копия снаряда / working copy of a shot
 MVI B,5
S0: MOV A,M
 STAX D
 INX H
 INX D
 DCR B
 JNZ S0
 POP H
 PUSH H
 CALL STEP                  ; Мячик отскакивает от краев, потолка и платформ; капля падает / Ball bounces off edges, ceiling, platforms; drop falls
 POP H
 LXI D,SH                   ; рабочая копия снаряда / working copy of a shot
 MVI B,5
S9: LDAX D
 MOV M,A
 INX H
 INX D
 DCR B
 JNZ S9
 LDA SH+1                   ; рабочая копия снаряда / working copy of a shot
 ORA A
 RZ
 MOV C,A
 LDA SH                     ; рабочая копия снаряда / working copy of a shot
 MOV B,A
 LDA PX                     ; X Болтика / Boltik X
 SUB B
 ADI 8
 CPI 17
 RNC
 LDA PY                     ; Y Болтика (снизу) / Boltik Y (from bottom)
 SUB C
 ADI 9
 CPI 19
 RNC
 JMP DIE                    ; Потеря жизни / Lose a life

; ------------------------------------------------------------
; Мячик отскакивает от краев, потолка и платформ; капля падает
; Ball bounces off edges, ceiling, platforms; drop falls
; ------------------------------------------------------------
STEP: LDA SH+1              ; рабочая копия снаряда / working copy of a shot
 ORA A
 RZ
 LDA SH+2                   ; рабочая копия снаряда / working copy of a shot
 ORA A
 JZ FALL
 LXI H,SH+4                 ; рабочая копия снаряда / working copy of a shot
 DCR M
 JZ GONE
; бок платформы или край экрана / side of a platform or the screen
 LDA SH+2                   ; рабочая копия снаряда / working copy of a shot
 ORA A
 MVI B,13
 JP H1X
 MVI B,2
H1X: LDA SH                 ; рабочая копия снаряда / working copy of a shot
 ADD B
 MOV B,A
 LDA SH+1                   ; рабочая копия снаряда / working copy of a shot
 ADI 8
 CALL PSOL                  ; NZ, если точка внутри видимой части платформы / NZ if the point is inside a platform's visible part
 JNZ FLIPX
 LDA SH                     ; рабочая копия снаряда / working copy of a shot
 ORA A
 JZ FX0
 CPI 240                    ; правый край / right edge
 JNZ MX
FX0: LDA SH+2               ; рабочая копия снаряда / working copy of a shot
 ORA A
 JZ MX
 MOV B,A
 LDA SH                     ; рабочая копия снаряда / working copy of a shot
 ORA A
 MOV A,B
 JNZ FX1
 ORA A
 JP MX
 JMP FLIPX
FX1: ORA A
 JM MX
FLIPX: LXI H,SH+2           ; рабочая копия снаряда / working copy of a shot
 CALL NEG
MX: LXI H,SH                ; рабочая копия снаряда / working copy of a shot
 MOV A,M
 LXI H,SH+2                 ; рабочая копия снаряда / working copy of a shot
 ADD M
 STA SH                     ; рабочая копия снаряда / working copy of a shot
; платформа сверху или снизу и потолок / platform above or below, and the ceiling
 LDA SH+3                   ; рабочая копия снаряда / working copy of a shot
 ORA A
 MVI B,12
 JP V1X
 MVI B,3
V1X: LDA SH+1               ; рабочая копия снаряда / working copy of a shot
 ADD B
 MOV C,A
 LDA SH                     ; рабочая копия снаряда / working copy of a shot
 ADI 8
 MOV B,A
 MOV A,C
 CALL PSOL                  ; NZ, если точка внутри видимой части платформы / NZ if the point is inside a platform's visible part
 JNZ FLIPY
 LDA SH+1                   ; рабочая копия снаряда / working copy of a shot
 CPI 224
 JC MY
 LDA SH+3                   ; рабочая копия снаряда / working copy of a shot
 ORA A
 JM MY
FLIPY: LXI H,SH+3           ; рабочая копия снаряда / working copy of a shot
 CALL NEG
MY: LDA SH+1                ; рабочая копия снаряда / working copy of a shot
 LXI H,SH+3                 ; рабочая копия снаряда / working copy of a shot
 ADD M
 STA SH+1                   ; рабочая копия снаряда / working copy of a shot
 CPI 4
 RNC
GONE: XRA A
 STA SH+1                   ; рабочая копия снаряда / working copy of a shot
 RET
FALL: LDA SH+1              ; рабочая копия снаряда / working copy of a shot
 SUI 2
 STA SH+1                   ; рабочая копия снаряда / working copy of a shot
 CPI 18
 JC GONE
 RET
NEG: MOV A,M
 CMA
 INR A
 MOV M,A
 RET
; NZ, если точка x=B, y=A внутри платформы / NZ if pixel x=B, y=A is inside the visible part of a platform

; ------------------------------------------------------------
; NZ, если точка внутри видимой части платформы
; NZ if the point is inside a platform's visible part
; ------------------------------------------------------------
PSOL: MOV C,A
 ANI 8
 RZ
 MOV A,C
 RRC
 RRC
 RRC
 RRC
 ANI 15
 MOV C,A
 JMP SOLID                  ; NZ, если на карте платформа в точке x=B, ряд C / NZ if the map has a platform at x=B, row C
; стрельба метателей и дронов / throwers and drones shoot

; ------------------------------------------------------------
; Стрельба метателей и дронов
; Launchers and drones shoot
; ------------------------------------------------------------
AI: MVI C,0
A1: MOV E,C
 MVI D,0
 LXI H,ETYPE                ; типы врагов: 0 колючка,1 метатель,2 дрон / enemy types: 0 spiker,1 launcher,2 drone
 DAD D
 MOV A,M
 ORA A
 JZ ANX
    ; тип / kind
 MOV B,A
 LXI H,ETIM                 ; таймеры стрельбы / shot timers
 DAD D
 DCR M
 JNZ ANX
 MVI M,8
 PUSH H
 MOV A,C
 ADD A
 ADD A
 ADD C
 MOV E,A
 LXI H,FOES                 ; 6 врагов по 5 байт / 6 enemies, 5 bytes each
 DAD D
    ; X врага / ex
 MOV D,M
 INX H
    ; Y врага / ey
 MOV E,M
 POP H
 MOV A,E
 CPI 255                    ; конец/нет объекта? / end / no object?
 JZ ANX
 PUSH H
 LXI H,SHOTS+1              ; 3 снаряда по 5 байт / 3 shots, 5 bytes each
 MOV A,M
 ORA A
 JZ FREE
 LXI H,SHOTS+6              ; 3 снаряда по 5 байт / 3 shots, 5 bytes each
 MOV A,M
 ORA A
 JZ FREE
 LXI H,SHOTS+11             ; 3 снаряда по 5 байт / 3 shots, 5 bytes each
 MOV A,M
 ORA A
 JNZ NOF
FREE: MOV A,B
 CPI 2
 JZ DROP
 LDA PY                     ; Y Болтика (снизу) / Boltik Y (from bottom)
 SUB E
 ADI 24
 CPI 49
 JNC NOF
 LDA PX                     ; X Болтика / Boltik X
 CMP D
 MVI B,2
 JNC TH1
 MVI B,254
TH1: MVI A,2
 JMP FIRE
DROP: LDA PY                ; Y Болтика (снизу) / Boltik Y (from bottom)
 CMP E
 JNC NOF
 LDA PX                     ; X Болтика / Boltik X
 SUB D
 ADI 40
 CPI 81
 JNC NOF
 MVI B,0
 MVI A,254
; HL -> y в ячейке, B=dx, A=dy / HL -> slot y, B=dx, A=dy
FIRE: MOV M,E
 DCX H
 PUSH PSW
 MOV A,D
 ANI 0FEH
 MOV M,A
 INX H
 INX H
 MOV M,B
 INX H
 POP PSW
 MOV M,A
 INX H
 MVI M,220
 POP H
 LDA LEVEL                  ; номер уровня 0-71 / level 0-71
 MOV B,A
 MVI A,130
 SUB B
 MOV M,A
 PUSH B
 LXI H,FXTHR                ; Звук броска / Throw sound
 SHLD SFXP                  ; текущий эффект / current effect
 POP B
 JMP ANX
NOF: POP H
ANX: INR C
 MOV A,C
 CPI 6
 JNZ A1
 RET
; ящик с сюрпризом / mystery crate

; ------------------------------------------------------------
; Ящик «?»: появление в случайном месте
; Mystery crate: random spawn
; ------------------------------------------------------------
CRATE: LDA CY               ; ящик Y (0 нет) / crate Y (0 none)
 ORA A
 JNZ CTOUCH
 LDA CLEFT                  ; ящиков осталось / crates left
 ORA A
 RZ
 LDA CTIM                   ; таймер ящика / crate timer
 DCR A
 STA CTIM                   ; таймер ящика / crate timer
 RNZ
 INR A
 STA CTIM                   ; таймер ящика / crate timer
 CALL RND                   ; Генератор случайных чисел / Random number generator
 ANI 0F0H
 MOV B,A
 CALL RND                   ; Генератор случайных чисел / Random number generator
 RRC
 RRC
 RRC
 RRC
 ANI 15
 CPI 11
 RNC
 ORA A
 RZ
 MOV C,A
 CALL SOLID                 ; NZ, если на карте платформа в точке x=B, ряд C / NZ if the map has a platform at x=B, row C
 RNZ
 DCR C
 CALL SOLID                 ; NZ, если на карте платформа в точке x=B, ряд C / NZ if the map has a platform at x=B, row C
 RZ
 INR C
 MOV A,C
 ADD A
 ADD A
 ADD A
 ADD A
 MOV C,A
 CALL HIT                   ; CY=1, если Болтик касается объекта в B,C / CY=1 if Boltik touches the object at B,C
 RC
 LXI H,GEMS                 ; предметы: x,y / items: x,y
 MVI E,5
C1: MOV A,M
 INX H
 CMP B
 JNZ C2
 MOV A,M
 CMP C
 RZ
C2: INX H
 DCR E
 JNZ C1
 MOV A,B
 STA CX                     ; ящик X / crate X
 MOV A,C
 STA CY                     ; ящик Y (0 нет) / crate Y (0 none)
 LXI H,CLEFT                ; ящиков осталось / crates left
 DCR M
 PUSH B
 LXI H,BOXA                 ; Ящик / Crate
 MVI D,0A0H
 CALL STAT                  ; Неподвижная картинка 16x16 / Static 16x16 picture
 POP B
 LXI H,BOXC
 MVI D,0C0H
 JMP STAT                   ; Неподвижная картинка 16x16 / Static 16x16 picture

; ------------------------------------------------------------
; Открытие ящика: очки, жизнь, очистка снарядов или враг
; Open crate: points, life, clear shots or an enemy
; ------------------------------------------------------------
CTOUCH: MOV C,A
 LDA CX                     ; ящик X / crate X
 MOV B,A
 CALL HIT                   ; CY=1, если Болтик касается объекта в B,C / CY=1 if Boltik touches the object at B,C
 RNC
 CALL GCLR                  ; Стереть предмет / Erase an item
 XRA A
 STA CY                     ; ящик Y (0 нет) / crate Y (0 none)
 CALL RND                   ; Генератор случайных чисел / Random number generator
 ANI 127
 ADI 100
 STA CTIM                   ; таймер ящика / crate timer
 LXI H,FXGEM
 SHLD SFXP                  ; текущий эффект / current effect
 CALL RND                   ; Генератор случайных чисел / Random number generator
 RLC
 RLC
 RLC
 ANI 7
 CPI 2
 JC BONUS
 JZ LIFE
 CPI 3
 JZ CALM
; новый враг вылетает и зависает сверху / a new enemy pops out and hovers overhead
 LXI H,FOES+21              ; 6 врагов по 5 байт / 6 enemies, 5 bytes each
 LXI D,ETYPE+4              ; типы врагов: 0 колючка,1 метатель,2 дрон / enemy types: 0 spiker,1 launcher,2 drone
 MOV A,M
 CPI 255                    ; конец/нет объекта? / end / no object?
 JZ SPAWN
 LXI H,FOES+26              ; 6 врагов по 5 байт / 6 enemies, 5 bytes each
 LXI D,ETYPE+5              ; типы врагов: 0 колючка,1 метатель,2 дрон / enemy types: 0 spiker,1 launcher,2 drone
 MOV A,M
 CPI 255                    ; конец/нет объекта? / end / no object?
 JNZ BONUS
SPAWN: MOV A,C
 ADI 32
 CPI 225
 JC SP1
 MVI A,224
SP1: MOV M,A
 DCX H
 MOV M,B
 INX H
 INX H
 MOV A,B
 CPI 128
 MVI A,2
 JC SP2
 MVI A,254
SP2: MOV M,A
 INX H
 MVI M,0
 INX H
 MVI M,240
 CALL RND                   ; Генератор случайных чисел / Random number generator
 RLC
 ANI 1
 INR A
 STAX D
 LXI H,FXSTOMP
 SHLD SFXP                  ; текущий эффект / current effect
 RET
BONUS: MVI A,5
 JMP ADDSC                  ; Прибавить A сотен очков (двоично-десятично) / Add A hundreds to the score (BCD)
CALM: XRA A
 STA SHOTS+1                ; 3 снаряда по 5 байт / 3 shots, 5 bytes each
 STA SHOTS+6                ; 3 снаряда по 5 байт / 3 shots, 5 bytes each
 STA SHOTS+11               ; 3 снаряда по 5 байт / 3 shots, 5 bytes each
 MVI A,2
 JMP ADDSC                  ; Прибавить A сотен очков (двоично-десятично) / Add A hundreds to the score (BCD)
LIFE: LDA LIVES             ; жизни / lives
 CPI 5
 JNC BONUS
 INR A
 STA LIVES                  ; жизни / lives
 DCR A
 ADD A
 ADD A
 ADD A
 ADD A
 MOV B,A
 MVI C,240
 LXI H,HERO_S               ; Болтик: 16 поз x 4 сдвига / Boltik: 16 poses x 4 shifts
 MVI D,0E0H
 JMP DRAW                   ; Сдвинутый заранее спрайт (B=x, C=y, D=плоскость) / Pre-shifted sprite (B=x, C=y, D=plane)
; HL = сдвинутый спрайт, B=x, C=y, D=плоскость / HL = preshifted sprite, B=x C=y D=plane

; ------------------------------------------------------------
; Сдвинутый заранее спрайт (B=x, C=y, D=плоскость)
; Pre-shifted sprite (B=x, C=y, D=plane)
; ------------------------------------------------------------
DRAW: PUSH D
 MOV A,B
 ANI 6
 ADD A
 ADD A
    ; смещение сдвига, умножение на 8 / (x&6)*8
 ADD A
 MOV E,A
 MVI D,0
 DAD D
 DAD D
    ; умножение на 24 / *24
 DAD D
 POP D
 CALL ADDR                  ; Адрес экрана: D=плоскость+x/8, E=y / Screen address: D=plane+x/8, E=y
 MVI C,3
; HL=данные, DE=экран, C=колонки по 16 байт / HL=data, DE=screen, C=columns of 16 bytes

; ------------------------------------------------------------
; Копирование C колонок по 16 байт
; Copy C columns of 16 bytes
; ------------------------------------------------------------
BLIT: MVI B,16
 PUSH D
BL1: MOV A,M
 STAX D
 INX H
 INR E
 DCR B
 JNZ BL1
 POP D
 INR D
 MOV A,D
 ANI 1FH
 RZ
 DCR C
 JNZ BLIT
 RET

; ------------------------------------------------------------
; Палитра игры: байт BBGGGRRR
; Game palette: byte BBGGGRRR
; ------------------------------------------------------------
PALT:
 DB 000H,0FFH,030H,0FFH,03FH,0FFH,0F8H,0FFH
 DB 007H,0FFH,007H,0FFH,007H,0FFH,007H,0FFH

; ------------------------------------------------------------
; Плитка платформы
; Platform tile
; ------------------------------------------------------------
TILE:
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 022H,022H,0FFH,088H,088H,0FFH,0FFH,0FFH
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 022H,022H,0FFH,088H,088H,0FFH,0FFH,0FFH

; ------------------------------------------------------------
; Болтик: 16 поз x 4 сдвига
; Boltik: 16 poses x 4 shifts
; ------------------------------------------------------------
HERO_S:
 DB 00FH,006H,006H,006H,00FH,00FH,02FH,02FH
 DB 03FH,007H,00FH,00DH,00DH,00FH,001H,001H
 DB 078H,060H,060H,060H,0F0H,0F0H,0F4H,0F4H
 DB 0FCH,0E0H,0F0H,050H,050H,0F0H,080H,080H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 003H,001H,001H,001H,003H,003H,00BH,00BH
 DB 00FH,001H,003H,003H,003H,003H,000H,000H
 DB 0DEH,098H,098H,098H,0FCH,0FCH,0FDH,0FDH
 DB 0FFH,0F8H,0FCH,054H,054H,0FCH,060H,060H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,002H,002H
 DB 003H,000H,000H,000H,000H,000H,000H,000H
 DB 0F7H,066H,066H,066H,0FFH,0FFH,0FFH,0FFH
 DB 0FFH,07EH,0FFH,0D5H,0D5H,0FFH,018H,018H
 DB 080H,000H,000H,000H,000H,000H,040H,040H
 DB 0C0H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 03DH,019H,019H,019H,03FH,03FH,0BFH,0BFH
 DB 0FFH,01FH,03FH,035H,035H,03FH,006H,006H
 DB 0E0H,080H,080H,080H,0C0H,0C0H,0D0H,0D0H
 DB 0F0H,080H,0C0H,040H,040H,0C0H,000H,000H
 DB 00FH,006H,006H,006H,00FH,00FH,02FH,02FH
 DB 03FH,007H,00FH,00DH,00FH,00FH,000H,000H
 DB 078H,060H,060H,060H,0F0H,0F0H,0F4H,0F4H
 DB 0FCH,0E0H,0F0H,050H,0F0H,0F0H,0C0H,060H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 003H,001H,001H,001H,003H,003H,00BH,00BH
 DB 00FH,001H,003H,003H,003H,003H,000H,000H
 DB 0DEH,098H,098H,098H,0FCH,0FCH,0FDH,0FDH
 DB 0FFH,0F8H,0FCH,054H,0FCH,0FCH,030H,018H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,002H,002H
 DB 003H,000H,000H,000H,000H,000H,000H,000H
 DB 0F7H,066H,066H,066H,0FFH,0FFH,0FFH,0FFH
 DB 0FFH,07EH,0FFH,0D5H,0FFH,0FFH,00CH,006H
 DB 080H,000H,000H,000H,000H,000H,040H,040H
 DB 0C0H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 03DH,019H,019H,019H,03FH,03FH,0BFH,0BFH
 DB 0FFH,01FH,03FH,035H,03FH,03FH,003H,001H
 DB 0E0H,080H,080H,080H,0C0H,0C0H,0D0H,0D0H
 DB 0F0H,080H,0C0H,040H,0C0H,0C0H,000H,080H
 DB 030H,038H,01CH,00EH,00FH,00FH,04FH,06FH
 DB 03FH,007H,00FH,00DH,00DH,00FH,001H,001H
 DB 01EH,01CH,038H,070H,0F0H,0F6H,0F4H,0F0H
 DB 0FCH,0E0H,0F0H,050H,050H,0F0H,080H,080H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 00CH,00EH,007H,003H,003H,003H,013H,01BH
 DB 00FH,001H,003H,003H,003H,003H,000H,000H
 DB 007H,007H,00EH,09CH,0FCH,0FDH,0FDH,0FCH
 DB 0FFH,0F8H,0FCH,054H,054H,0FCH,060H,060H
 DB 080H,000H,000H,000H,000H,080H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 003H,003H,001H,000H,000H,000H,004H,006H
 DB 003H,000H,000H,000H,000H,000H,000H,000H
 DB 001H,081H,0C3H,0E7H,0FFH,0FFH,0FFH,0FFH
 DB 0FFH,07EH,0FFH,0D5H,0D5H,0FFH,018H,018H
 DB 0E0H,0C0H,080H,000H,000H,060H,040H,000H
 DB 0C0H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,001H,001H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 0C0H,0E0H,070H,039H,03FH,03FH,03FH,0BFH
 DB 0FFH,01FH,03FH,035H,035H,03FH,006H,006H
 DB 078H,070H,0E0H,0C0H,0C0H,0D8H,0D0H,0C0H
 DB 0F0H,080H,0C0H,040H,040H,0C0H,000H,000H
 DB 00FH,006H,006H,006H,00FH,00FH,02FH,02FH
 DB 03FH,007H,00FH,00DH,00DH,00FH,001H,001H
 DB 000H,000H,0E0H,060H,0F0H,0F0H,0F4H,0F4H
 DB 0FCH,0E0H,0F0H,050H,050H,0F0H,080H,080H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 003H,001H,001H,001H,003H,003H,00BH,00BH
 DB 00FH,001H,003H,003H,003H,003H,000H,000H
 DB 0C0H,080H,0B8H,098H,0FCH,0FCH,0FDH,0FDH
 DB 0FFH,0F8H,0FCH,054H,054H,0FCH,060H,060H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,002H,002H
 DB 003H,000H,000H,000H,000H,000H,000H,000H
 DB 0F0H,060H,06EH,066H,0FFH,0FFH,0FFH,0FFH
 DB 0FFH,07EH,0FFH,0D5H,0D5H,0FFH,018H,018H
 DB 000H,000H,000H,000H,000H,000H,040H,040H
 DB 0C0H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 03CH,018H,01BH,019H,03FH,03FH,0BFH,0BFH
 DB 0FFH,01FH,03FH,035H,035H,03FH,006H,006H
 DB 000H,000H,080H,080H,0C0H,0C0H,0D0H,0D0H
 DB 0F0H,080H,0C0H,040H,040H,0C0H,000H,000H
 DB 00EH,00CH,006H,003H,00FH,06FH,02FH,00FH
 DB 03FH,007H,00FH,00DH,00DH,00FH,001H,001H
 DB 070H,060H,0C0H,0C0H,0F0H,0F0H,0F2H,0F6H
 DB 0FCH,0E0H,0F0H,050H,050H,0F0H,080H,080H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 003H,003H,001H,000H,003H,01BH,00BH,003H
 DB 00FH,001H,003H,003H,003H,003H,000H,000H
 DB 09CH,018H,0B0H,0F0H,0FCH,0FCH,0FCH,0FDH
 DB 0FFH,0F8H,0FCH,054H,054H,0FCH,060H,060H
 DB 000H,000H,000H,000H,000H,000H,080H,080H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,006H,002H,000H
 DB 003H,000H,000H,000H,000H,000H,000H,000H
 DB 0E7H,0C6H,06CH,03CH,0FFH,0FFH,0FFH,0FFH
 DB 0FFH,07EH,0FFH,0D5H,0D5H,0FFH,018H,018H
 DB 000H,000H,000H,000H,000H,000H,020H,060H
 DB 0C0H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,001H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 039H,031H,01BH,00FH,03FH,0BFH,0BFH,03FH
 DB 0FFH,01FH,03FH,035H,035H,03FH,006H,006H
 DB 0C0H,080H,000H,000H,0C0H,0C0H,0C8H,0D8H
 DB 0F0H,080H,0C0H,040H,040H,0C0H,000H,000H
 DB 000H,000H,007H,006H,00FH,00FH,02FH,02FH
 DB 03FH,007H,00FH,00DH,00DH,00FH,001H,001H
 DB 078H,060H,060H,060H,0F0H,0F0H,0F4H,0F4H
 DB 0FCH,0E0H,0F0H,050H,050H,0F0H,080H,080H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,001H,001H,003H,003H,00BH,00BH
 DB 00FH,001H,003H,003H,003H,003H,000H,000H
 DB 01EH,018H,0D8H,098H,0FCH,0FCH,0FDH,0FDH
 DB 0FFH,0F8H,0FCH,054H,054H,0FCH,060H,060H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,002H,002H
 DB 003H,000H,000H,000H,000H,000H,000H,000H
 DB 007H,006H,076H,066H,0FFH,0FFH,0FFH,0FFH
 DB 0FFH,07EH,0FFH,0D5H,0D5H,0FFH,018H,018H
 DB 080H,000H,000H,000H,000H,000H,040H,040H
 DB 0C0H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 001H,001H,01DH,019H,03FH,03FH,0BFH,0BFH
 DB 0FFH,01FH,03FH,035H,035H,03FH,006H,006H
 DB 0E0H,080H,080H,080H,0C0H,0C0H,0D0H,0D0H
 DB 0F0H,080H,0C0H,040H,040H,0C0H,000H,000H
 DB 000H,000H,01EH,00EH,00FH,00FH,00FH,00FH
 DB 0FFH,007H,00FH,06DH,06DH,06FH,001H,001H
 DB 000H,000H,078H,070H,0F0H,0F0H,0F0H,0F0H
 DB 0FFH,0E0H,0F0H,056H,056H,0F6H,080H,080H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,007H,003H,003H,003H,003H,003H
 DB 03FH,001H,003H,01BH,01BH,01BH,000H,000H
 DB 000H,000H,09EH,09CH,0FCH,0FCH,0FCH,0FCH
 DB 0FFH,0F8H,0FCH,055H,055H,0FDH,060H,060H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 0C0H,000H,000H,080H,080H,080H,000H,000H
 DB 000H,000H,001H,000H,000H,000H,000H,000H
 DB 00FH,000H,000H,006H,006H,006H,000H,000H
 DB 000H,000H,0E7H,0E7H,0FFH,0FFH,0FFH,0FFH
 DB 0FFH,07EH,0FFH,0D5H,0D5H,0FFH,018H,018H
 DB 000H,000H,080H,000H,000H,000H,000H,000H
 DB 0F0H,000H,000H,060H,060H,060H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 003H,000H,000H,001H,001H,001H,000H,000H
 DB 000H,000H,079H,039H,03FH,03FH,03FH,03FH
 DB 0FFH,01FH,03FH,0B5H,0B5H,0BFH,006H,006H
 DB 000H,000H,0E0H,0C0H,0C0H,0C0H,0C0H,0C0H
 DB 0FCH,080H,0C0H,058H,058H,0D8H,000H,000H
 DB 038H,030H,018H,00CH,00FH,00FH,00FH,08FH
 DB 0FFH,007H,00FH,00DH,00DH,00FH,001H,001H
 DB 00EH,00CH,018H,030H,0F0H,0F0H,0F0H,0F1H
 DB 0FFH,0E0H,0F0H,050H,050H,0F0H,080H,080H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 00EH,00CH,006H,003H,003H,003H,003H,023H
 DB 03FH,001H,003H,003H,003H,003H,000H,000H
 DB 003H,003H,006H,00CH,0FCH,0FCH,0FCH,0FCH
 DB 0FFH,0F8H,0FCH,054H,054H,0FCH,060H,060H
 DB 080H,000H,000H,000H,000H,000H,000H,040H
 DB 0C0H,000H,000H,000H,000H,000H,000H,000H
 DB 003H,003H,001H,000H,000H,000H,000H,008H
 DB 00FH,000H,000H,000H,000H,000H,000H,000H
 DB 080H,000H,081H,0C3H,0FFH,0FFH,0FFH,0FFH
 DB 0FFH,07EH,0FFH,0D5H,0D5H,0FFH,018H,018H
 DB 0E0H,0C0H,080H,000H,000H,000H,000H,010H
 DB 0F0H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,002H
 DB 003H,000H,000H,000H,000H,000H,000H,000H
 DB 0E0H,0C0H,060H,030H,03FH,03FH,03FH,03FH
 DB 0FFH,01FH,03FH,035H,035H,03FH,006H,006H
 DB 038H,030H,060H,0C0H,0C0H,0C0H,0C0H,0C4H
 DB 0FCH,080H,0C0H,040H,040H,0C0H,000H,000H
 DB 01EH,006H,006H,006H,00FH,00FH,02FH,02FH
 DB 03FH,007H,00FH,00AH,00AH,00FH,001H,001H
 DB 0F0H,060H,060H,060H,0F0H,0F0H,0F4H,0F4H
 DB 0FCH,0E0H,0F0H,0B0H,0B0H,0F0H,080H,080H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 007H,001H,001H,001H,003H,003H,00BH,00BH
 DB 00FH,001H,003H,002H,002H,003H,000H,000H
 DB 0BCH,098H,098H,098H,0FCH,0FCH,0FDH,0FDH
 DB 0FFH,0F8H,0FCH,0ACH,0ACH,0FCH,060H,060H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 001H,000H,000H,000H,000H,000H,002H,002H
 DB 003H,000H,000H,000H,000H,000H,000H,000H
 DB 0EFH,066H,066H,066H,0FFH,0FFH,0FFH,0FFH
 DB 0FFH,07EH,0FFH,0ABH,0ABH,0FFH,018H,018H
 DB 000H,000H,000H,000H,000H,000H,040H,040H
 DB 0C0H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 07BH,019H,019H,019H,03FH,03FH,0BFH,0BFH
 DB 0FFH,01FH,03FH,02AH,02AH,03FH,006H,006H
 DB 0C0H,080H,080H,080H,0C0H,0C0H,0D0H,0D0H
 DB 0F0H,080H,0C0H,0C0H,0C0H,0C0H,000H,000H
 DB 01EH,006H,006H,006H,00FH,00FH,02FH,02FH
 DB 03FH,007H,00FH,00AH,00FH,00FH,003H,006H
 DB 0F0H,060H,060H,060H,0F0H,0F0H,0F4H,0F4H
 DB 0FCH,0E0H,0F0H,0B0H,0F0H,0F0H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 007H,001H,001H,001H,003H,003H,00BH,00BH
 DB 00FH,001H,003H,002H,003H,003H,000H,001H
 DB 0BCH,098H,098H,098H,0FCH,0FCH,0FDH,0FDH
 DB 0FFH,0F8H,0FCH,0ACH,0FCH,0FCH,0C0H,080H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 001H,000H,000H,000H,000H,000H,002H,002H
 DB 003H,000H,000H,000H,000H,000H,000H,000H
 DB 0EFH,066H,066H,066H,0FFH,0FFH,0FFH,0FFH
 DB 0FFH,07EH,0FFH,0ABH,0FFH,0FFH,030H,060H
 DB 000H,000H,000H,000H,000H,000H,040H,040H
 DB 0C0H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 07BH,019H,019H,019H,03FH,03FH,0BFH,0BFH
 DB 0FFH,01FH,03FH,02AH,03FH,03FH,00CH,018H
 DB 0C0H,080H,080H,080H,0C0H,0C0H,0D0H,0D0H
 DB 0F0H,080H,0C0H,0C0H,0C0H,0C0H,000H,000H
 DB 078H,038H,01CH,00EH,00FH,06FH,02FH,00FH
 DB 03FH,007H,00FH,00AH,00AH,00FH,001H,001H
 DB 00CH,01CH,038H,070H,0F0H,0F0H,0F2H,0F6H
 DB 0FCH,0E0H,0F0H,0B0H,0B0H,0F0H,080H,080H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 01EH,00EH,007H,003H,003H,01BH,00BH,003H
 DB 00FH,001H,003H,002H,002H,003H,000H,000H
 DB 003H,007H,00EH,09CH,0FCH,0FCH,0FCH,0FDH
 DB 0FFH,0F8H,0FCH,0ACH,0ACH,0FCH,060H,060H
 DB 000H,000H,000H,000H,000H,000H,080H,080H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 007H,003H,001H,000H,000H,006H,002H,000H
 DB 003H,000H,000H,000H,000H,000H,000H,000H
 DB 080H,081H,0C3H,0E7H,0FFH,0FFH,0FFH,0FFH
 DB 0FFH,07EH,0FFH,0ABH,0ABH,0FFH,018H,018H
 DB 0C0H,0C0H,080H,000H,000H,000H,020H,060H
 DB 0C0H,000H,000H,000H,000H,000H,000H,000H
 DB 001H,000H,000H,000H,000H,001H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 0E0H,0E0H,070H,039H,03FH,0BFH,0BFH,03FH
 DB 0FFH,01FH,03FH,02AH,02AH,03FH,006H,006H
 DB 030H,070H,0E0H,0C0H,0C0H,0C0H,0C8H,0D8H
 DB 0F0H,080H,0C0H,0C0H,0C0H,0C0H,000H,000H
 DB 000H,000H,007H,006H,00FH,00FH,02FH,02FH
 DB 03FH,007H,00FH,00AH,00AH,00FH,001H,001H
 DB 0F0H,060H,060H,060H,0F0H,0F0H,0F4H,0F4H
 DB 0FCH,0E0H,0F0H,0B0H,0B0H,0F0H,080H,080H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,001H,001H,003H,003H,00BH,00BH
 DB 00FH,001H,003H,002H,002H,003H,000H,000H
 DB 03CH,018H,0D8H,098H,0FCH,0FCH,0FDH,0FDH
 DB 0FFH,0F8H,0FCH,0ACH,0ACH,0FCH,060H,060H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,002H,002H
 DB 003H,000H,000H,000H,000H,000H,000H,000H
 DB 00FH,006H,076H,066H,0FFH,0FFH,0FFH,0FFH
 DB 0FFH,07EH,0FFH,0ABH,0ABH,0FFH,018H,018H
 DB 000H,000H,000H,000H,000H,000H,040H,040H
 DB 0C0H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 003H,001H,01DH,019H,03FH,03FH,0BFH,0BFH
 DB 0FFH,01FH,03FH,02AH,02AH,03FH,006H,006H
 DB 0C0H,080H,080H,080H,0C0H,0C0H,0D0H,0D0H
 DB 0F0H,080H,0C0H,0C0H,0C0H,0C0H,000H,000H
 DB 00EH,006H,003H,003H,00FH,00FH,04FH,06FH
 DB 03FH,007H,00FH,00AH,00AH,00FH,001H,001H
 DB 070H,030H,060H,0C0H,0F0H,0F6H,0F4H,0F0H
 DB 0FCH,0E0H,0F0H,0B0H,0B0H,0F0H,080H,080H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 003H,001H,000H,000H,003H,003H,013H,01BH
 DB 00FH,001H,003H,002H,002H,003H,000H,000H
 DB 09CH,08CH,0D8H,0F0H,0FCH,0FDH,0FDH,0FCH
 DB 0FFH,0F8H,0FCH,0ACH,0ACH,0FCH,060H,060H
 DB 000H,000H,000H,000H,000H,080H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,004H,006H
 DB 003H,000H,000H,000H,000H,000H,000H,000H
 DB 0E7H,063H,036H,03CH,0FFH,0FFH,0FFH,0FFH
 DB 0FFH,07EH,0FFH,0ABH,0ABH,0FFH,018H,018H
 DB 000H,000H,000H,000H,000H,060H,040H,000H
 DB 0C0H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,001H,001H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 039H,018H,00DH,00FH,03FH,03FH,03FH,0BFH
 DB 0FFH,01FH,03FH,02AH,02AH,03FH,006H,006H
 DB 0C0H,0C0H,080H,000H,0C0H,0D8H,0D0H,0C0H
 DB 0F0H,080H,0C0H,0C0H,0C0H,0C0H,000H,000H
 DB 01EH,006H,006H,006H,00FH,00FH,02FH,02FH
 DB 03FH,007H,00FH,00AH,00AH,00FH,001H,001H
 DB 000H,000H,0E0H,060H,0F0H,0F0H,0F4H,0F4H
 DB 0FCH,0E0H,0F0H,0B0H,0B0H,0F0H,080H,080H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 007H,001H,001H,001H,003H,003H,00BH,00BH
 DB 00FH,001H,003H,002H,002H,003H,000H,000H
 DB 080H,080H,0B8H,098H,0FCH,0FCH,0FDH,0FDH
 DB 0FFH,0F8H,0FCH,0ACH,0ACH,0FCH,060H,060H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 001H,000H,000H,000H,000H,000H,002H,002H
 DB 003H,000H,000H,000H,000H,000H,000H,000H
 DB 0E0H,060H,06EH,066H,0FFH,0FFH,0FFH,0FFH
 DB 0FFH,07EH,0FFH,0ABH,0ABH,0FFH,018H,018H
 DB 000H,000H,000H,000H,000H,000H,040H,040H
 DB 0C0H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 078H,018H,01BH,019H,03FH,03FH,0BFH,0BFH
 DB 0FFH,01FH,03FH,02AH,02AH,03FH,006H,006H
 DB 000H,000H,080H,080H,0C0H,0C0H,0D0H,0D0H
 DB 0F0H,080H,0C0H,0C0H,0C0H,0C0H,000H,000H
 DB 000H,000H,01EH,00EH,00FH,00FH,00FH,00FH
 DB 0FFH,007H,00FH,06AH,06AH,06FH,001H,001H
 DB 000H,000H,078H,070H,0F0H,0F0H,0F0H,0F0H
 DB 0FFH,0E0H,0F0H,0B6H,0B6H,0F6H,080H,080H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,007H,003H,003H,003H,003H,003H
 DB 03FH,001H,003H,01AH,01AH,01BH,000H,000H
 DB 000H,000H,09EH,09CH,0FCH,0FCH,0FCH,0FCH
 DB 0FFH,0F8H,0FCH,0ADH,0ADH,0FDH,060H,060H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 0C0H,000H,000H,080H,080H,080H,000H,000H
 DB 000H,000H,001H,000H,000H,000H,000H,000H
 DB 00FH,000H,000H,006H,006H,006H,000H,000H
 DB 000H,000H,0E7H,0E7H,0FFH,0FFH,0FFH,0FFH
 DB 0FFH,07EH,0FFH,0ABH,0ABH,0FFH,018H,018H
 DB 000H,000H,080H,000H,000H,000H,000H,000H
 DB 0F0H,000H,000H,060H,060H,060H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 003H,000H,000H,001H,001H,001H,000H,000H
 DB 000H,000H,079H,039H,03FH,03FH,03FH,03FH
 DB 0FFH,01FH,03FH,0AAH,0AAH,0BFH,006H,006H
 DB 000H,000H,0E0H,0C0H,0C0H,0C0H,0C0H,0C0H
 DB 0FCH,080H,0C0H,0D8H,0D8H,0D8H,000H,000H
 DB 070H,030H,018H,00CH,00FH,00FH,00FH,08FH
 DB 0FFH,007H,00FH,00AH,00AH,00FH,001H,001H
 DB 01CH,00CH,018H,030H,0F0H,0F0H,0F0H,0F1H
 DB 0FFH,0E0H,0F0H,0B0H,0B0H,0F0H,080H,080H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 01CH,00CH,006H,003H,003H,003H,003H,023H
 DB 03FH,001H,003H,002H,002H,003H,000H,000H
 DB 007H,003H,006H,00CH,0FCH,0FCH,0FCH,0FCH
 DB 0FFH,0F8H,0FCH,0ACH,0ACH,0FCH,060H,060H
 DB 000H,000H,000H,000H,000H,000H,000H,040H
 DB 0C0H,000H,000H,000H,000H,000H,000H,000H
 DB 007H,003H,001H,000H,000H,000H,000H,008H
 DB 00FH,000H,000H,000H,000H,000H,000H,000H
 DB 001H,000H,081H,0C3H,0FFH,0FFH,0FFH,0FFH
 DB 0FFH,07EH,0FFH,0ABH,0ABH,0FFH,018H,018H
 DB 0C0H,0C0H,080H,000H,000H,000H,000H,010H
 DB 0F0H,000H,000H,000H,000H,000H,000H,000H
 DB 001H,000H,000H,000H,000H,000H,000H,002H
 DB 003H,000H,000H,000H,000H,000H,000H,000H
 DB 0C0H,0C0H,060H,030H,03FH,03FH,03FH,03FH
 DB 0FFH,01FH,03FH,02AH,02AH,03FH,006H,006H
 DB 070H,030H,060H,0C0H,0C0H,0C0H,0C0H,0C4H
 DB 0FCH,080H,0C0H,0C0H,0C0H,0C0H,000H,000H

; ------------------------------------------------------------
; Шрифт 8x8 (латиница, цифры, кириллица)
; 8x8 font (Latin, digits, Cyrillic)
; ------------------------------------------------------------
FONT:
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,038H,044H,064H,054H,04CH,044H,038H
 DB 000H,038H,010H,010H,010H,010H,030H,010H
 DB 000H,07CH,020H,010H,008H,004H,044H,038H
 DB 000H,038H,044H,004H,008H,010H,008H,07CH
 DB 000H,008H,008H,07CH,048H,028H,018H,008H
 DB 000H,038H,044H,004H,004H,078H,040H,07CH
 DB 000H,038H,044H,044H,078H,040H,020H,018H
 DB 000H,020H,020H,020H,010H,008H,004H,07CH
 DB 000H,038H,044H,044H,038H,044H,044H,038H
 DB 000H,030H,008H,004H,03CH,044H,044H,038H
 DB 000H,044H,044H,07CH,044H,044H,044H,038H
 DB 000H,078H,044H,044H,078H,044H,044H,078H
 DB 000H,038H,044H,040H,040H,040H,044H,038H
 DB 000H,070H,048H,044H,044H,044H,048H,070H
 DB 000H,07CH,040H,040H,078H,040H,040H,07CH
 DB 000H,040H,040H,040H,078H,040H,040H,07CH
 DB 000H,03CH,044H,044H,05CH,040H,044H,038H
 DB 000H,044H,044H,044H,07CH,044H,044H,044H
 DB 000H,038H,010H,010H,010H,010H,010H,038H
 DB 000H,030H,048H,008H,008H,008H,008H,01CH
 DB 000H,044H,048H,050H,060H,050H,048H,044H
 DB 000H,07CH,040H,040H,040H,040H,040H,040H
 DB 000H,044H,044H,044H,054H,054H,06CH,044H
 DB 000H,044H,044H,04CH,054H,064H,044H,044H
 DB 000H,038H,044H,044H,044H,044H,044H,038H
 DB 000H,040H,040H,040H,078H,044H,044H,078H
 DB 000H,034H,048H,054H,044H,044H,044H,038H
 DB 000H,044H,048H,050H,078H,044H,044H,078H
 DB 000H,078H,004H,004H,038H,040H,040H,03CH
 DB 000H,010H,010H,010H,010H,010H,010H,07CH
 DB 000H,038H,044H,044H,044H,044H,044H,044H
 DB 000H,010H,028H,044H,044H,044H,044H,044H
 DB 000H,028H,054H,054H,054H,044H,044H,044H
 DB 000H,044H,044H,028H,010H,028H,044H,044H
 DB 000H,010H,010H,010H,028H,044H,044H,044H
 DB 000H,07CH,040H,020H,010H,008H,004H,07CH
 DB 000H,000H,000H,000H,07CH,000H,000H,000H
 DB 000H,078H,044H,044H,078H,040H,040H,07CH
 DB 000H,040H,040H,040H,040H,040H,044H,07CH
 DB 000H,044H,07CH,028H,028H,028H,028H,018H
 DB 000H,054H,054H,054H,038H,054H,054H,054H
 DB 000H,038H,044H,004H,018H,004H,044H,038H
 DB 000H,044H,044H,064H,054H,04CH,044H,044H
 DB 000H,044H,044H,064H,054H,04CH,044H,010H
 DB 000H,044H,024H,024H,024H,024H,024H,01CH
 DB 000H,044H,044H,044H,044H,044H,044H,07CH
 DB 000H,038H,044H,004H,03CH,044H,044H,044H
 DB 000H,010H,038H,054H,054H,054H,038H,010H
 DB 000H,004H,07CH,048H,048H,048H,048H,048H
 DB 000H,004H,004H,004H,03CH,044H,044H,044H
 DB 000H,07CH,054H,054H,054H,054H,054H,054H
 DB 000H,004H,07CH,054H,054H,054H,054H,054H
 DB 000H,064H,054H,054H,064H,044H,044H,044H
 DB 000H,078H,044H,044H,078H,040H,040H,040H
 DB 000H,038H,044H,004H,01CH,004H,044H,038H
 DB 000H,048H,054H,054H,074H,054H,054H,048H
 DB 000H,044H,024H,014H,03CH,044H,044H,03CH
 DB 000H,000H,030H,030H,000H,030H,030H,000H
 DB 000H,034H,048H,054H,020H,050H,048H,030H
 DB 000H,008H,010H,020H,020H,020H,010H,008H
 DB 000H,020H,010H,008H,008H,008H,010H,020H

; ------------------------------------------------------------
; Логотип
; Logo
; ------------------------------------------------------------
LOGO:
 DB 000H,000H,0FFH,0FFH,0C0H,0C0H,0C0H,0C0H
 DB 0FFH,0FFH,0C0H,0C0H,0C0H,0C0H,0FFH,0FFH
 DB 000H,000H,003H,003H,0CCH,0CCH,0CCH,0CCH
 DB 00CH,00CH,0CCH,0CCH,0CCH,0CCH,003H,003H
 DB 000H,000H,0F0H,0F0H,00CH,00CH,00CH,00CH
 DB 00CH,00CH,00CH,00CH,00CH,00CH,0F0H,0F0H
 DB 000H,000H,0FFH,0FFH,0C0H,0C0H,0C0H,0C0H
 DB 0C0H,0C0H,0C0H,0C0H,0C0H,0C0H,0C0H,0C0H
 DB 000H,000H,0C0H,0C0H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,00FH,00FH
 DB 000H,000H,0C0H,0C0H,0C0H,0C0H,0C0H,0C0H
 DB 0C0H,0C0H,0C0H,0C0H,0C0H,0C0H,0FCH,0FCH
 DB 000H,000H,03FH,03FH,00CH,00CH,00CH,00CH
 DB 00CH,00CH,00CH,00CH,00CH,00CH,03FH,03FH
 DB 000H,000H,00CH,00CH,00CH,00CH,00CH,00CH
 DB 00FH,00FH,00CH,00CH,00CH,00CH,00CH,00CH
 DB 000H,000H,00CH,00CH,030H,030H,0C0H,0C0H
 DB 000H,000H,0C0H,0C0H,030H,030H,00CH,00CH

; ------------------------------------------------------------
; Колючка
; Spiker
; ------------------------------------------------------------
FOE_S:
 DB 000H,078H,038H,01FH,03FH,0FFH,07FH,07FH
 DB 033H,033H,01FH,00FH,019H,011H,000H,000H
 DB 000H,01EH,01CH,0F8H,0FCH,0FFH,0FEH,0FEH
 DB 0CCH,0CCH,0F8H,0F0H,098H,088H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,01EH,00EH,007H,00FH,03FH,01FH,01FH
 DB 00CH,00CH,007H,003H,006H,004H,000H,000H
 DB 000H,007H,007H,0FEH,0FFH,0FFH,0FFH,0FFH
 DB 0F3H,0F3H,0FEH,0FCH,066H,062H,000H,000H
 DB 000H,080H,000H,000H,000H,0C0H,080H,080H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,007H,003H,001H,003H,00FH,007H,007H
 DB 003H,003H,001H,000H,001H,001H,000H,000H
 DB 000H,081H,081H,0FFH,0FFH,0FFH,0FFH,0FFH
 DB 03CH,03CH,0FFH,0FFH,099H,018H,000H,000H
 DB 000H,0E0H,0C0H,080H,0C0H,0F0H,0E0H,0E0H
 DB 0C0H,0C0H,080H,000H,080H,080H,000H,000H
 DB 000H,001H,000H,000H,000H,003H,001H,001H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,0E0H,0E0H,07FH,0FFH,0FFH,0FFH,0FFH
 DB 0CFH,0CFH,07FH,03FH,066H,046H,000H,000H
 DB 000H,078H,070H,0E0H,0F0H,0FCH,0F8H,0F8H
 DB 030H,030H,0E0H,0C0H,060H,020H,000H,000H

; ------------------------------------------------------------
; Старый спрайт кристалла (не используется)
; Old crystal sprite (unused)
; ------------------------------------------------------------
GEMS_S:
 DB 000H,000H,000H,000H,001H,003H,007H,00FH
 DB 01FH,01BH,00DH,006H,003H,001H,000H,000H
 DB 000H,000H,000H,000H,080H,0C0H,0E0H,0F0H
 DB 0F8H,0F8H,0F0H,0E0H,0C0H,080H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H

; ------------------------------------------------------------
; 72 уровня по 62 байта: карта 32, предметы 10, враги 20
; 72 levels, 62 bytes each: map 32, items 10, enemies 20
; ------------------------------------------------------------
DATA:
 DB 0FFH,0FFH,000H,000H,07EH,07FH,000H,000H
 DB 07FH,0FEH,000H,000H,07EH,0FCH,000H,000H
 DB 000H,000H,0FEH,0FEH,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 080H,0A0H,050H,030H,040H,0A0H,090H,050H
 DB 040H,070H,000H,0FFH,000H,000H,000H,000H
 DB 0FFH,000H,000H,000H,000H,0FFH,000H,000H
 DB 000H,000H,0FFH,000H,000H,000H,0FFH,0FFH
 DB 000H,000H,07FH,07EH,000H,000H,03FH,0FEH
 DB 000H,000H,03FH,07EH,000H,000H,000H,000H
 DB 0FEH,0FEH,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,0E0H,0A0H
 DB 050H,070H,0D0H,030H,030H,030H,050H,0A0H
 DB 000H,0FFH,000H,000H,000H,000H,0FFH,000H
 DB 000H,000H,000H,0FFH,000H,000H,000H,000H
 DB 0FFH,000H,000H,000H,0FFH,0FFH,000H,000H
 DB 07FH,03FH,000H,000H,07EH,03FH,000H,000H
 DB 03FH,07FH,000H,000H,000H,000H,0FEH,03FH
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,0F0H,0A0H,010H,030H
 DB 000H,0A0H,020H,0A0H,0F0H,070H,000H,0FFH
 DB 000H,000H,000H,000H,0FFH,000H,000H,000H
 DB 000H,0FFH,000H,000H,000H,000H,0FFH,000H
 DB 000H,000H,0FFH,0FFH,000H,000H,0FEH,07FH
 DB 000H,000H,03FH,07FH,000H,000H,0FCH,03FH
 DB 000H,000H,000H,000H,03FH,07FH,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,0F0H,050H,060H,050H,0C0H,0A0H
 DB 0A0H,0A0H,0C0H,070H,0C8H,070H,0FFH,0A0H
 DB 0F0H,000H,0FFH,000H,000H,000H,000H,0FFH
 DB 000H,000H,000H,000H,0FFH,000H,000H,000H
 DB 0FFH,0FFH,000H,000H,0FEH,07FH,000H,000H
 DB 0FEH,07FH,000H,000H,0FEH,0FEH,000H,000H
 DB 000H,000H,07EH,0FEH,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 040H,030H,0F0H,030H,0D0H,0A0H,0C0H,050H
 DB 090H,050H,0B0H,0A0H,0FFH,080H,0E0H,000H
 DB 0FFH,000H,000H,000H,000H,0FFH,000H,000H
 DB 000H,000H,0FFH,000H,000H,000H,0FFH,0FFH
 DB 000H,000H,07FH,03FH,000H,000H,0FEH,07FH
 DB 000H,000H,0FEH,07EH,000H,000H,000H,000H
 DB 0FEH,03FH,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,030H,0A0H
 DB 060H,050H,0B0H,050H,0B0H,0A0H,0F0H,050H
 DB 0C0H,050H,001H,090H,0F0H,000H,0FFH,000H
 DB 000H,000H,000H,0FFH,000H,000H,000H,000H
 DB 0FFH,000H,000H,000H,0FFH,0FFH,000H,000H
 DB 03FH,07EH,000H,000H,0FCH,07FH,000H,000H
 DB 07FH,07FH,000H,000H,000H,000H,07FH,03FH
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,090H,070H,060H,0A0H
 DB 0C0H,050H,040H,030H,050H,050H,0C8H,0A0H
 DB 0FFH,0A0H,0F0H,000H,0FFH,000H,000H,000H
 DB 000H,0FFH,000H,000H,000H,000H,0FFH,000H
 DB 000H,000H,0FFH,0FFH,000H,000H,0FEH,0FEH
 DB 000H,000H,03FH,07FH,000H,000H,0FCH,0FCH
 DB 000H,000H,000H,000H,0FEH,07EH,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,0B0H,070H,0D0H,070H,050H,030H
 DB 070H,050H,030H,0A0H,0C0H,050H,0FFH,090H
 DB 0F0H,000H,0FFH,000H,000H,000H,000H,0FFH
 DB 000H,000H,000H,000H,0FFH,000H,000H,000H
 DB 0FFH,0FFH,000H,000H,03FH,0FEH,000H,000H
 DB 07FH,03FH,000H,000H,0FCH,0FCH,000H,000H
 DB 000H,000H,0FCH,07FH,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 020H,0A0H,0D0H,070H,050H,030H,020H,030H
 DB 030H,050H,0A8H,070H,0FFH,080H,0D0H,000H
 DB 0FFH,000H,000H,000H,000H,0FFH,000H,000H
 DB 000H,000H,0FFH,000H,000H,000H,0FFH,0FFH
 DB 000H,000H,03FH,07EH,000H,000H,0FEH,07FH
 DB 000H,000H,07FH,0FCH,000H,000H,000H,000H
 DB 03FH,0FCH,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,050H
 DB 0A0H,050H,0A0H,070H,010H,070H,030H,070H
 DB 0A8H,070H,0FFH,080H,0D0H,000H,0FFH,000H
 DB 000H,000H,000H,0FFH,000H,000H,000H,000H
 DB 0FFH,000H,000H,000H,0FFH,0FFH,000H,000H
 DB 03FH,03FH,000H,000H,03FH,07EH,000H,000H
 DB 0FEH,03FH,000H,000H,000H,000H,0FEH,0FEH
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,0F0H,070H,0C0H,0A0H
 DB 040H,050H,030H,030H,0C0H,050H,030H,070H
 DB 001H,000H,060H,000H,0FFH,000H,000H,000H
 DB 000H,0FFH,000H,000H,000H,000H,0FFH,000H
 DB 000H,000H,0FFH,0FFH,000H,000H,0FEH,0FEH
 DB 000H,000H,0FEH,0FEH,000H,000H,07EH,03FH
 DB 000H,000H,000H,000H,03FH,03FH,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,060H,050H,0E0H,030H,090H,030H
 DB 060H,0A0H,0E0H,070H,038H,070H,001H,010H
 DB 060H,000H,0FFH,000H,000H,000H,000H,0FFH
 DB 000H,000H,000H,000H,0FFH,000H,000H,000H
 DB 0FFH,0FFH,000H,000H,000H,000H,07FH,07EH
 DB 000H,000H,000H,000H,07FH,0FEH,000H,000H
 DB 000H,000H,07FH,07FH,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 0A0H,040H,0E0H,040H,0E0H,070H,050H,040H
 DB 050H,0A0H,0C0H,0A0H,001H,090H,0F0H,000H
 DB 0FFH,000H,000H,000H,000H,0FFH,000H,000H
 DB 000H,000H,0FFH,000H,000H,000H,0FFH,0FFH
 DB 000H,000H,000H,000H,07FH,07FH,000H,000H
 DB 000H,000H,07EH,0FEH,000H,000H,000H,000H
 DB 07FH,07FH,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,020H,0A0H
 DB 0A0H,040H,010H,040H,030H,070H,020H,070H
 DB 0C0H,040H,0FFH,090H,0F0H,000H,0FFH,000H
 DB 000H,000H,000H,0FFH,000H,000H,000H,000H
 DB 0FFH,000H,000H,000H,0FFH,0FFH,000H,000H
 DB 000H,000H,07EH,03FH,000H,000H,000H,000H
 DB 0FEH,07EH,000H,000H,000H,000H,0FCH,0FCH
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,030H,0A0H,090H,0A0H
 DB 010H,0A0H,030H,070H,040H,040H,0A8H,0A0H
 DB 0FFH,080H,0D0H,000H,0FFH,000H,000H,000H
 DB 000H,0FFH,000H,000H,000H,000H,0FFH,000H
 DB 000H,000H,0FFH,0FFH,000H,000H,000H,000H
 DB 03FH,07FH,000H,000H,000H,000H,0FEH,07FH
 DB 000H,000H,000H,000H,0FCH,07FH,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,0F0H,0A0H,040H,040H,010H,070H
 DB 050H,040H,0F0H,040H,0C0H,040H,001H,090H
 DB 0F0H,000H,0FFH,000H,000H,000H,000H,0FFH
 DB 000H,000H,000H,000H,0FFH,000H,000H,000H
 DB 0FFH,0FFH,000H,000H,000H,000H,03FH,0FEH
 DB 000H,000H,000H,000H,07EH,0FEH,000H,000H
 DB 000H,000H,0FEH,07FH,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 0D0H,070H,060H,070H,0C0H,0A0H,0A0H,040H
 DB 0D0H,040H,0C0H,0A0H,001H,090H,0F0H,000H
 DB 0FFH,000H,000H,000H,000H,0FFH,000H,000H
 DB 000H,000H,0FFH,000H,000H,000H,0FFH,0FFH
 DB 000H,000H,000H,000H,07EH,03FH,000H,000H
 DB 000H,000H,07FH,07EH,000H,000H,000H,000H
 DB 0FEH,0FEH,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,090H,070H
 DB 0A0H,0A0H,0B0H,0A0H,0B0H,070H,0C0H,040H
 DB 0B8H,070H,001H,090H,0E0H,000H,0FFH,000H
 DB 000H,000H,000H,0FFH,000H,000H,000H,000H
 DB 0FFH,000H,000H,000H,0FFH,0FFH,000H,000H
 DB 000H,000H,0FCH,07FH,000H,000H,000H,000H
 DB 0FCH,0FEH,000H,000H,000H,000H,0FCH,0FEH
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,0D0H,040H,010H,0A0H
 DB 020H,070H,0B0H,070H,040H,070H,0B0H,070H
 DB 0FFH,080H,0E0H,000H,0FFH,000H,000H,000H
 DB 000H,0FFH,000H,000H,000H,000H,0FFH,000H
 DB 000H,000H,0FFH,03FH,000H,000H,000H,000H
 DB 0FCH,0FEH,000H,000H,000H,000H,07EH,07FH
 DB 000H,000H,000H,000H,07FH,07FH,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,040H,040H,0E0H,0A0H,050H,0A0H
 DB 0D0H,070H,0D0H,040H,040H,0A0H,001H,010H
 DB 070H,000H,0FFH,000H,000H,000H,000H,0FFH
 DB 000H,000H,000H,000H,0FFH,000H,000H,000H
 DB 0F3H,0FFH,000H,000H,000H,000H,07FH,03FH
 DB 000H,000H,000H,000H,0FCH,07FH,000H,000H
 DB 000H,000H,07FH,03FH,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 010H,040H,050H,0A0H,0E0H,0A0H,050H,070H
 DB 0B0H,0A0H,0C8H,040H,001H,0A0H,0F0H,000H
 DB 0FFH,000H,000H,000H,000H,0FFH,000H,000H
 DB 000H,000H,0FFH,000H,000H,000H,0FFH,03FH
 DB 000H,000H,000H,000H,01FH,03EH,000H,000H
 DB 000H,000H,0FCH,03FH,000H,000H,000H,000H
 DB 07EH,0F8H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,020H,070H
 DB 060H,040H,050H,040H,0D0H,070H,0B0H,040H
 DB 0C8H,070H,001H,0A0H,0F0H,000H,0FFH,000H
 DB 000H,000H,000H,0FFH,000H,000H,000H,000H
 DB 0FFH,000H,000H,000H,0FFH,0F3H,000H,000H
 DB 000H,000H,0FCH,0FCH,000H,000H,000H,000H
 DB 0FCH,01FH,000H,000H,000H,000H,07CH,07EH
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,040H,0A0H,090H,040H
 DB 040H,040H,0A0H,0A0H,0B0H,0A0H,088H,010H
 DB 0FFH,060H,0B0H,028H,070H,001H,000H,050H
 DB 000H,0FFH,000H,000H,000H,000H,0FFH,000H
 DB 000H,000H,0FFH,03FH,000H,000H,000H,000H
 DB 0F8H,07EH,000H,000H,000H,000H,03EH,03EH
 DB 000H,000H,000H,000H,01FH,03EH,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,040H,070H,030H,0A0H,070H,0A0H
 DB 0A0H,040H,050H,0A0H,040H,070H,001H,020H
 DB 060H,0C0H,070H,001H,0A0H,0E0H,000H,0FFH
 DB 000H,000H,000H,000H,0FFH,000H,000H,000H
 DB 0F3H,0FFH,000H,000H,000H,000H,0F8H,07EH
 DB 000H,000H,000H,000H,0FCH,0F8H,000H,000H
 DB 000H,000H,0FCH,07CH,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 050H,070H,0D0H,0A0H,0B0H,040H,020H,070H
 DB 0E0H,040H,0B0H,0A0H,001H,090H,0D0H,020H
 DB 040H,0FFH,000H,040H,000H,0FFH,000H,000H
 DB 000H,000H,0FFH,000H,000H,000H,0F3H,0FFH
 DB 000H,000H,000H,000H,0F8H,0FCH,000H,000H
 DB 000H,000H,0F8H,0F8H,000H,000H,000H,000H
 DB 03EH,07CH,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,0C0H,070H
 DB 080H,040H,090H,040H,040H,040H,0A0H,070H
 DB 0B0H,0A0H,001H,090H,0D0H,020H,070H,001H
 DB 000H,040H,000H,0FFH,000H,000H,000H,000H
 DB 0FFH,000H,000H,000H,0FFH,03FH,000H,000H
 DB 000H,000H,01FH,0FCH,000H,000H,000H,000H
 DB 0FCH,03EH,000H,000H,000H,000H,03FH,07EH
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,030H,040H,0A0H,040H
 DB 0B0H,040H,010H,070H,050H,070H,0C0H,070H
 DB 0FFH,0A0H,0E0H,0C8H,010H,0FFH,0A0H,0F0H
 DB 000H,0FFH,000H,000H,000H,000H,0FFH,000H
 DB 000H,000H,0FFH,0F3H,000H,000H,000H,000H
 DB 03FH,07EH,000H,000H,000H,000H,0F8H,03EH
 DB 000H,000H,000H,000H,07CH,07EH,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,0C0H,040H,020H,040H,0E0H,070H
 DB 0C0H,070H,070H,040H,088H,010H,001H,060H
 DB 0B0H,0B8H,040H,0FFH,090H,0E0H,000H,0FFH
 DB 000H,000H,000H,000H,0FFH,000H,000H,000H
 DB 0F3H,0FFH,000H,000H,000H,000H,03FH,03FH
 DB 000H,000H,000H,000H,03FH,0F8H,000H,000H
 DB 000H,000H,03FH,03EH,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 040H,0A0H,040H,070H,070H,0A0H,0B0H,0A0H
 DB 0D0H,040H,0A0H,070H,001H,080H,0C0H,048H
 DB 040H,001H,020H,070H,000H,0FFH,000H,000H
 DB 000H,000H,0FFH,000H,000H,000H,0F3H,0FFH
 DB 000H,000H,000H,000H,0FCH,03EH,000H,000H
 DB 000H,000H,03FH,07EH,000H,000H,000H,000H
 DB 01FH,01FH,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,0F0H,0A0H
 DB 0E0H,070H,010H,040H,0E0H,0A0H,020H,070H
 DB 048H,070H,0FFH,020H,070H,028H,040H,001H
 DB 000H,050H,000H,0FFH,000H,000H,000H,000H
 DB 0FFH,000H,000H,000H,0FFH,03FH,000H,000H
 DB 000H,000H,07CH,0F8H,000H,000H,000H,000H
 DB 07EH,07CH,000H,000H,000H,000H,0F8H,07EH
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,0B0H,0A0H,050H,040H
 DB 0B0H,040H,040H,040H,0E0H,0A0H,038H,070H
 DB 0FFH,010H,060H,030H,040H,001H,010H,050H
 DB 000H,0FFH,000H,000H,000H,000H,0FFH,000H
 DB 000H,000H,0F3H,0FFH,000H,000H,000H,000H
 DB 03FH,0F8H,000H,000H,000H,000H,03EH,01FH
 DB 000H,000H,000H,000H,03FH,01FH,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,030H,070H,060H,070H,060H,0A0H
 DB 0F0H,0A0H,0B0H,040H,0A0H,040H,0FFH,080H
 DB 0C0H,048H,0A0H,0FFH,020H,070H,000H,0FFH
 DB 000H,000H,000H,000H,0FFH,000H,000H,000H
 DB 0FFH,0F3H,000H,000H,000H,000H,07EH,000H
 DB 000H,000H,000H,000H,0FCH,07EH,000H,000H
 DB 000H,000H,07CH,03FH,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 040H,040H,0E0H,070H,0B0H,070H,0C0H,0A0H
 DB 050H,0A0H,088H,010H,0FFH,060H,0B0H,0B8H
 DB 070H,0FFH,090H,0E0H,000H,0FFH,000H,000H
 DB 000H,000H,0FFH,000H,000H,000H,0FFH,0F3H
 DB 000H,000H,000H,000H,0F8H,0FCH,000H,000H
 DB 000H,000H,01FH,07EH,000H,000H,000H,000H
 DB 0FCH,07CH,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,040H,040H
 DB 080H,040H,0A0H,0A0H,030H,040H,040H,070H
 DB 028H,0A0H,001H,000H,050H,050H,070H,001H
 DB 030H,070H,000H,0FFH,000H,000H,000H,000H
 DB 0FFH,000H,000H,000H,0FFH,0F3H,000H,000H
 DB 000H,000H,000H,03EH,000H,000H,000H,000H
 DB 000H,03FH,000H,000H,000H,000H,03FH,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,0B0H,070H,020H,0A0H
 DB 0D0H,040H,030H,0A0H,0B0H,040H,0C8H,070H
 DB 001H,0A0H,0F0H,0C0H,040H,001H,0A0H,0E0H
 DB 000H,0FFH,000H,000H,000H,000H,0FFH,000H
 DB 000H,000H,0FFH,0F3H,000H,000H,000H,000H
 DB 0F8H,03EH,000H,000H,000H,000H,03FH,000H
 DB 000H,000H,000H,000H,03FH,0FCH,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,010H,040H,030H,040H,090H,0A0H
 DB 020H,0A0H,000H,040H,0C0H,040H,0FFH,0A0H
 DB 0E0H,0A8H,0A0H,001H,080H,0D0H,000H,0FFH
 DB 000H,000H,000H,000H,0FFH,000H,000H,000H
 DB 0F3H,0FFH,000H,000H,000H,000H,03EH,0F8H
 DB 000H,000H,000H,000H,07EH,07EH,000H,000H
 DB 000H,000H,07EH,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 060H,040H,0B0H,070H,030H,040H,040H,0A0H
 DB 040H,070H,0A0H,040H,0FFH,080H,0C0H,038H
 DB 0A0H,0FFH,010H,060H,000H,0FFH,000H,000H
 DB 000H,000H,0FFH,000H,000H,000H,0F3H,0F3H
 DB 000H,000H,000H,000H,0FCH,000H,000H,000H
 DB 000H,000H,0FCH,03FH,000H,000H,000H,000H
 DB 000H,07EH,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,040H,070H
 DB 0B0H,0A0H,010H,040H,000H,040H,0A0H,070H
 DB 028H,040H,001H,000H,050H,088H,010H,0FFH
 DB 060H,0B0H,000H,0FFH,000H,000H,000H,000H
 DB 0FFH,000H,000H,000H,0F3H,03FH,000H,000H
 DB 000H,000H,03EH,01FH,000H,000H,000H,000H
 DB 0FCH,000H,000H,000H,000H,000H,07EH,01FH
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,010H,0A0H,060H,040H
 DB 050H,0A0H,030H,070H,060H,0A0H,0D0H,040H
 DB 001H,0B0H,0F0H,038H,0A0H,001H,010H,060H
 DB 0C8H,010H,0FFH,0A0H,0F0H,000H,0FFH,000H
 DB 000H,000H,0FFH,033H,000H,000H,000H,000H
 DB 000H,07EH,000H,000H,000H,000H,07CH,03FH
 DB 000H,000H,000H,000H,07EH,03EH,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,0A0H,0A0H,0B0H,0A0H,0C0H,0A0H
 DB 0E0H,070H,0E0H,0A0H,038H,0A0H,001H,010H
 DB 060H,0B8H,040H,001H,090H,0E0H,0C8H,070H
 DB 001H,0A0H,0F0H,000H,0FFH,000H,000H,000H
 DB 0F3H,03FH,000H,000H,000H,000H,03EH,03EH
 DB 000H,000H,000H,000H,01FH,0FCH,000H,000H
 DB 000H,000H,07CH,0F8H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 070H,070H,040H,0A0H,030H,0A0H,080H,070H
 DB 0A0H,0A0H,0C0H,040H,0FEH,0A0H,0E0H,0A8H
 DB 070H,0FEH,080H,0D0H,040H,040H,0FEH,020H
 DB 060H,000H,0FFH,000H,000H,000H,0F3H,0F3H
 DB 000H,000H,000H,000H,07EH,07EH,000H,000H
 DB 000H,000H,03FH,0FCH,000H,000H,000H,000H
 DB 07CH,0F8H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,010H,040H
 DB 070H,070H,040H,040H,0B0H,070H,060H,070H
 DB 0A0H,0A0H,0FFH,080H,0C0H,038H,040H,001H
 DB 010H,060H,048H,070H,0FFH,020H,070H,000H
 DB 0FFH,000H,000H,000H,0F3H,0F3H,000H,000H
 DB 000H,000H,0F0H,01EH,000H,000H,000H,000H
 DB 03EH,0F0H,000H,000H,000H,000H,0F0H,07CH
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,0D0H,0A0H,0C0H,0A0H
 DB 080H,070H,020H,040H,030H,070H,098H,070H
 DB 0FEH,080H,0B0H,088H,010H,0FFH,060H,0B0H
 DB 018H,040H,001H,000H,030H,000H,0FFH,000H
 DB 000H,000H,0FFH,033H,000H,000H,000H,000H
 DB 000H,07CH,000H,000H,000H,000H,01FH,03EH
 DB 000H,000H,000H,000H,03EH,07CH,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,060H,070H,090H,0A0H,0C0H,0A0H
 DB 030H,070H,0C0H,070H,0B0H,040H,002H,090H
 DB 0D0H,040H,0A0H,0FEH,020H,060H,0C0H,070H
 DB 0FEH,0A0H,0E0H,000H,0FFH,000H,000H,000H
 DB 0F3H,03FH,000H,000H,000H,000H,00FH,03CH
 DB 000H,000H,000H,000H,000H,0F8H,000H,000H
 DB 000H,000H,000H,03CH,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 0C0H,040H,0C0H,070H,0A0H,040H,070H,040H
 DB 040H,040H,0B8H,0A0H,002H,0A0H,0D0H,0C8H
 DB 010H,002H,0A0H,0F0H,0A0H,070H,0FFH,080H
 DB 0C0H,000H,0FFH,000H,000H,000H,0F3H,0F3H
 DB 000H,000H,000H,000H,00FH,000H,000H,000H
 DB 000H,000H,000H,0F0H,000H,000H,000H,000H
 DB 0F0H,00FH,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,0D0H,0A0H
 DB 040H,040H,0A0H,070H,0E0H,0A0H,050H,040H
 DB 088H,010H,0FFH,060H,0B0H,0D8H,0A0H,002H
 DB 0C0H,0F0H,018H,0A0H,001H,000H,030H,000H
 DB 0FFH,000H,000H,000H,0FFH,033H,000H,000H
 DB 000H,000H,03EH,000H,000H,000H,000H,000H
 DB 078H,0F0H,000H,000H,000H,000H,07CH,01FH
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,090H,070H,020H,0A0H
 DB 020H,070H,030H,0A0H,040H,0A0H,0D0H,0A0H
 DB 002H,0B0H,0F0H,098H,070H,0FEH,080H,0B0H
 DB 030H,0A0H,0FFH,010H,050H,000H,0FFH,000H
 DB 000H,000H,0FFH,033H,000H,000H,000H,000H
 DB 03CH,000H,000H,000H,000H,000H,000H,0F0H
 DB 000H,000H,000H,000H,000H,0F8H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,050H,040H,090H,0A0H,090H,070H
 DB 0A0H,0A0H,0C0H,0A0H,038H,040H,002H,020H
 DB 050H,098H,070H,002H,080H,0B0H,0A0H,0A0H
 DB 002H,080H,0C0H,000H,0FFH,000H,000H,000H
 DB 0F3H,0F3H,000H,000H,000H,000H,0F8H,0F0H
 DB 000H,000H,000H,000H,0F8H,0F0H,000H,000H
 DB 000H,000H,00FH,0F0H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 020H,040H,0A0H,040H,050H,0A0H,0A0H,070H
 DB 020H,070H,020H,070H,002H,000H,040H,098H
 DB 040H,0FEH,080H,0B0H,058H,0A0H,0FEH,040H
 DB 070H,000H,0FFH,000H,000H,000H,0FFH,033H
 DB 000H,000H,000H,000H,01FH,01EH,000H,000H
 DB 000H,000H,0F8H,03EH,000H,000H,000H,000H
 DB 07CH,01FH,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,0D0H,040H
 DB 040H,040H,020H,0A0H,0F0H,0A0H,060H,040H
 DB 0C0H,070H,002H,0A0H,0E0H,0C8H,040H,0FEH
 DB 0B0H,0E0H,030H,0A0H,0FEH,010H,050H,000H
 DB 0FFH,000H,000H,000H,0F3H,0F3H,000H,000H
 DB 000H,000H,000H,07CH,000H,000H,000H,000H
 DB 01FH,03CH,000H,000H,000H,000H,03EH,03CH
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,0D0H,040H,040H,070H
 DB 0C0H,0A0H,060H,0A0H,0B0H,0A0H,0B8H,0A0H
 DB 0FEH,0A0H,0D0H,0B0H,040H,002H,090H,0D0H
 DB 0B8H,070H,0FEH,0A0H,0D0H,000H,0FFH,000H
 DB 000H,000H,0FFH,033H,000H,000H,000H,000H
 DB 03CH,07CH,000H,000H,000H,000H,0F8H,01EH
 DB 000H,000H,000H,000H,000H,01EH,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,0E0H,070H,0E0H,0A0H,0B0H,0A0H
 DB 030H,040H,0C0H,0A0H,038H,040H,002H,020H
 DB 050H,020H,070H,002H,000H,040H,0C8H,070H
 DB 002H,0B0H,0E0H,000H,0FFH,000H,000H,000H
 DB 0FFH,033H,000H,000H,000H,000H,0F0H,01FH
 DB 000H,000H,000H,000H,07CH,03EH,000H,000H
 DB 000H,000H,01EH,07CH,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 0A0H,0A0H,060H,0A0H,0E0H,070H,0A0H,070H
 DB 0D0H,040H,030H,070H,002H,010H,050H,018H
 DB 040H,002H,000H,030H,0B0H,0A0H,0FEH,090H
 DB 0D0H,000H,0FFH,000H,000H,000H,0F3H,0F3H
 DB 000H,000H,000H,000H,01FH,000H,000H,000H
 DB 000H,000H,07CH,01EH,000H,000H,000H,000H
 DB 03EH,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,030H,0A0H
 DB 070H,040H,0E0H,070H,020H,0A0H,060H,0A0H
 DB 050H,040H,0FEH,030H,070H,040H,0A0H,0FEH
 DB 020H,060H,088H,010H,0FEH,060H,0B0H,000H
 DB 0FFH,000H,000H,000H,0F3H,03FH,000H,000H
 DB 000H,000H,03EH,0F8H,000H,000H,000H,000H
 DB 000H,0F8H,000H,000H,000H,000H,03EH,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,020H,040H,090H,040H
 DB 090H,070H,0C0H,070H,020H,0A0H,040H,040H
 DB 0FEH,020H,060H,0A0H,070H,0FFH,080H,0C0H
 DB 0C8H,010H,0FEH,0A0H,0F0H,0A0H,040H,0FEH
 DB 080H,0C0H,0F3H,033H,000H,000H,000H,000H
 DB 0F0H,03EH,000H,000H,000H,000H,03CH,0F0H
 DB 000H,000H,000H,000H,000H,03CH,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,0A0H,070H,0B0H,040H,010H,040H
 DB 030H,040H,0A0H,0A0H,018H,040H,0FEH,000H
 DB 030H,0C0H,040H,002H,0A0H,0E0H,0B8H,0A0H
 DB 002H,0A0H,0D0H,038H,070H,0FFH,020H,050H
 DB 0F3H,033H,000H,000H,000H,000H,000H,0F8H
 DB 000H,000H,000H,000H,00FH,0F8H,000H,000H
 DB 000H,000H,078H,01EH,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 080H,070H,060H,070H,0C0H,0A0H,040H,070H
 DB 0B0H,040H,0C8H,0A0H,0FEH,0B0H,0E0H,058H
 DB 070H,002H,040H,070H,0A0H,040H,0FEH,080H
 DB 0C0H,028H,0A0H,0FEH,010H,040H,0F3H,033H
 DB 000H,000H,000H,000H,0F0H,01FH,000H,000H
 DB 000H,000H,01EH,07CH,000H,000H,000H,000H
 DB 01FH,0F8H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,040H
 DB 040H,070H,030H,040H,0E0H,040H,0D0H,070H
 DB 048H,070H,002H,030H,060H,0B0H,070H,0FEH
 DB 090H,0D0H,0A0H,0A0H,001H,080H,0C0H,0D0H
 DB 040H,0FEH,0B0H,0F0H,0F3H,033H,000H,000H
 DB 000H,000H,0F8H,01FH,000H,000H,000H,000H
 DB 000H,03EH,000H,000H,000H,000H,000H,03EH
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,0E0H,070H,0B0H,070H
 DB 0C0H,070H,0D0H,040H,0F0H,040H,0D0H,040H
 DB 002H,0B0H,0F0H,020H,040H,002H,000H,040H
 DB 0C0H,0A0H,0FEH,0A0H,0E0H,0C0H,070H,001H
 DB 0A0H,0E0H,0F3H,033H,000H,000H,000H,000H
 DB 00FH,01EH,000H,000H,000H,000H,01FH,0F0H
 DB 000H,000H,000H,000H,000H,03EH,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,040H,070H,0E0H,040H,0A0H,0A0H
 DB 0D0H,040H,0B0H,0A0H,0C8H,040H,002H,0B0H
 DB 0E0H,058H,040H,0FEH,040H,070H,050H,070H
 DB 0FEH,030H,070H,0C0H,0A0H,0FEH,0A0H,0E0H
 DB 0F3H,033H,000H,000H,000H,000H,0F0H,07CH
 DB 000H,000H,000H,000H,03EH,000H,000H,000H
 DB 000H,000H,07CH,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 040H,0A0H,0B0H,040H,0C0H,040H,050H,0A0H
 DB 030H,070H,0B0H,040H,001H,090H,0D0H,040H
 DB 070H,002H,020H,060H,030H,0A0H,0FEH,010H
 DB 050H,018H,040H,0FEH,000H,030H,0F3H,033H
 DB 000H,000H,000H,000H,01EH,078H,000H,000H
 DB 000H,000H,0F0H,03EH,000H,000H,000H,000H
 DB 01EH,0F8H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,0C0H,040H
 DB 050H,0A0H,0A0H,040H,0B0H,070H,060H,040H
 DB 048H,0A0H,001H,030H,060H,018H,070H,0FEH
 DB 000H,030H,048H,040H,002H,030H,060H,0A8H
 DB 040H,002H,090H,0C0H,0F3H,033H,000H,000H
 DB 000H,000H,03CH,0F8H,000H,000H,000H,000H
 DB 01EH,000H,000H,000H,000H,000H,078H,00FH
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,050H,040H,0A0H,040H
 DB 030H,040H,020H,040H,040H,040H,028H,0A0H
 DB 002H,010H,040H,038H,040H,002H,020H,050H
 DB 0A0H,040H,002H,080H,0C0H,048H,070H,0FEH
 DB 030H,060H,0F3H,033H,000H,000H,000H,000H
 DB 000H,007H,000H,000H,000H,000H,000H,078H
 DB 000H,000H,000H,000H,00EH,078H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,050H,0A0H,090H,070H,0B0H,070H
 DB 0F0H,040H,0E0H,040H,050H,0A0H,002H,040H
 DB 060H,0A8H,0A0H,0FEH,090H,0C0H,0E0H,040H
 DB 001H,0D0H,0F0H,0A8H,070H,0FEH,090H,0C0H
 DB 0F3H,033H,000H,000H,000H,000H,0F0H,00FH
 DB 000H,000H,000H,000H,03CH,000H,000H,000H
 DB 000H,000H,000H,038H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 050H,070H,020H,070H,030H,040H,020H,040H
 DB 0E0H,040H,018H,040H,0FFH,000H,030H,0D8H
 DB 040H,002H,0C0H,0F0H,038H,070H,0FEH,020H
 DB 050H,0B0H,0A0H,0FFH,0A0H,0C0H,0F3H,033H
 DB 000H,000H,000H,000H,0E0H,007H,000H,000H
 DB 000H,000H,078H,00FH,000H,000H,000H,000H
 DB 00FH,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,030H,070H
 DB 060H,0A0H,0E0H,040H,0F0H,040H,020H,040H
 DB 0D8H,070H,002H,0C0H,0F0H,028H,070H,002H
 DB 010H,040H,058H,0A0H,001H,040H,070H,0E0H
 DB 040H,0FFH,0D0H,0F0H,0F3H,033H,000H,000H
 DB 000H,000H,007H,000H,000H,000H,000H,000H
 DB 01EH,038H,000H,000H,000H,000H,0E0H,078H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,0C0H,0A0H,060H,040H
 DB 000H,0A0H,070H,040H,090H,0A0H,010H,0A0H
 DB 0FEH,000H,020H,060H,040H,0FEH,050H,070H
 DB 0B0H,070H,0FEH,0A0H,0C0H,048H,070H,002H
 DB 030H,060H,0F3H,033H,000H,000H,000H,000H
 DB 0E0H,00FH,000H,000H,000H,000H,070H,01CH
 DB 000H,000H,000H,000H,038H,00FH,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,0D0H,0A0H,0E0H,0A0H,030H,070H
 DB 010H,040H,020H,070H,010H,040H,002H,000H
 DB 020H,0C0H,070H,0FEH,0B0H,0D0H,030H,0A0H
 DB 002H,020H,040H,0D8H,040H,001H,0C0H,0F0H
 DB 0F3H,033H,000H,000H,000H,000H,01CH,000H
 DB 000H,000H,000H,000H,01EH,070H,000H,000H
 DB 000H,000H,070H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 010H,0A0H,030H,0A0H,040H,070H,050H,040H
 DB 090H,070H,0A0H,070H,002H,090H,0B0H,040H
 DB 040H,0FFH,030H,050H,020H,0A0H,0FEH,010H
 DB 030H,048H,070H,002H,030H,060H,0F3H,033H
 DB 000H,000H,000H,000H,01CH,038H,000H,000H
 DB 000H,000H,000H,0F0H,000H,000H,000H,000H
 DB 000H,070H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,0B0H,040H
 DB 090H,070H,050H,040H,090H,0A0H,040H,040H
 DB 098H,070H,0FEH,080H,0B0H,0A0H,0A0H,0FEH
 DB 090H,0B0H,040H,040H,002H,030H,050H,0B0H
 DB 040H,002H,0A0H,0C0H,0F3H,033H,000H,000H
 DB 000H,000H,00FH,000H,000H,000H,000H,000H
 DB 0E0H,000H,000H,000H,000H,000H,007H,038H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,0B0H,0A0H,050H,0A0H
 DB 060H,040H,070H,040H,040H,040H,0B0H,0A0H
 DB 002H,0A0H,0C0H,058H,040H,0FEH,040H,070H
 DB 010H,070H,002H,000H,020H,060H,0A0H,0FEH
 DB 050H,070H,0F3H,033H,000H,000H,000H,000H
 DB 007H,01CH,000H,000H,000H,000H,01EH,0F0H
 DB 000H,000H,000H,000H,01CH,0F0H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,030H,070H,0D0H,040H,050H,040H
 DB 0C0H,040H,060H,070H,040H,0A0H,0FEH,030H
 DB 050H,098H,070H,002H,080H,0B0H,060H,040H
 DB 002H,050H,070H,0C0H,040H,002H,0B0H,0D0H

; ------------------------------------------------------------
; Текстовые строки (коды шрифта)
; Text strings (font codes)
; ------------------------------------------------------------
SLV:
 DB 016H,00FH,020H,00FH,016H,000H,0FFH
SOVER:
 DB 011H,00BH,017H,00FH,000H,019H,020H,00FH
 DB 01CH,0FFH
SWIN:
 DB 000H,023H,019H,01FH,000H,021H,013H,018H
 DB 000H,0FFH
SSC:
 DB 01DH,00DH,019H,01CH,00FH,000H,0FFH
SNAME:
 DB 00FH,018H,01EH,00FH,01CH,000H,018H,00BH
 DB 017H,00FH,0FFH
SPAUSE:
 DB 02EH,00BH,02FH,02AH,00BH,0FFH
SBLANK:
 DB 000H,000H,000H,000H,000H,0FFH
SHI:
 DB 01AH,00FH,015H,019H,01AH,028H,035H,000H
 DB 000H,000H,000H,0FFH

; ------------------------------------------------------------
; Спрайт метателя
; Launcher sprite
; ------------------------------------------------------------
THR_S:
 DB 000H,07CH,03CH,01FH,03FH,060H,0F7H,0F0H
 DB 07FH,03FH,027H,027H,03FH,070H,060H,000H
 DB 000H,03EH,03CH,0F8H,0FCH,006H,0EFH,00FH
 DB 0FEH,0FCH,0E4H,0E4H,0FCH,00EH,006H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,01FH,00FH,007H,00FH,018H,03DH,03CH
 DB 01FH,00FH,009H,009H,00FH,01CH,018H,000H
 DB 000H,00FH,00FH,0FEH,0FFH,001H,0FBH,003H
 DB 0FFH,0FFH,0F9H,0F9H,0FFH,003H,001H,000H
 DB 000H,080H,000H,000H,000H,080H,0C0H,0C0H
 DB 080H,000H,000H,000H,000H,080H,080H,000H
 DB 000H,007H,003H,001H,003H,006H,00FH,00FH
 DB 007H,003H,002H,002H,003H,007H,006H,000H
 DB 000H,0C3H,0C3H,0FFH,0FFH,000H,07EH,000H
 DB 0FFH,0FFH,07EH,07EH,0FFH,000H,000H,000H
 DB 000H,0E0H,0C0H,080H,0C0H,060H,0F0H,0F0H
 DB 0E0H,0C0H,040H,040H,0C0H,0E0H,060H,000H
 DB 000H,001H,000H,000H,000H,001H,003H,003H
 DB 001H,000H,000H,000H,000H,001H,001H,000H
 DB 000H,0F0H,0F0H,07FH,0FFH,080H,0DFH,0C0H
 DB 0FFH,0FFH,09FH,09FH,0FFH,0C0H,080H,000H
 DB 000H,0F8H,0F0H,0E0H,0F0H,018H,0BCH,03CH
 DB 0F8H,0F0H,090H,090H,0F0H,038H,018H,000H

; ------------------------------------------------------------
; Спрайт дрона
; Drone sprite
; ------------------------------------------------------------
FLY_S:
 DB 000H,000H,006H,002H,007H,01FH,03CH,07FH
 DB 073H,073H,03FH,01FH,010H,0FEH,000H,000H
 DB 000H,000H,060H,040H,0E0H,0F8H,03CH,0FEH
 DB 0CEH,0CEH,0FCH,0F8H,008H,07FH,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,001H,000H,001H,007H,00FH,01FH
 DB 01CH,01CH,00FH,007H,004H,03FH,000H,000H
 DB 000H,000H,098H,090H,0F8H,0FEH,00FH,0FFH
 DB 0F3H,0F3H,0FFH,0FEH,002H,09FH,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,080H
 DB 080H,080H,000H,000H,000H,0C0H,000H,000H
 DB 000H,000H,000H,000H,000H,001H,003H,007H
 DB 007H,007H,003H,001H,001H,00FH,000H,000H
 DB 000H,000H,066H,024H,07EH,0FFH,0C3H,0FFH
 DB 03CH,03CH,0FFH,0FFH,000H,0E7H,000H,000H
 DB 000H,000H,000H,000H,000H,080H,0C0H,0E0H
 DB 0E0H,0E0H,0C0H,080H,080H,0F0H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,001H
 DB 001H,001H,000H,000H,000H,003H,000H,000H
 DB 000H,000H,019H,009H,01FH,07FH,0F0H,0FFH
 DB 0CFH,0CFH,0FFH,07FH,040H,0F9H,000H,000H
 DB 000H,000H,080H,000H,080H,0E0H,0F0H,0F8H
 DB 038H,038H,0F0H,0E0H,020H,0FCH,000H,000H

; ------------------------------------------------------------
; Мячик
; Ball
; ------------------------------------------------------------
BALL_S:
 DB 000H,000H,000H,000H,003H,007H,00FH,00FH
 DB 00BH,00DH,007H,003H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,0C0H,0E0H,0F0H,0F0H
 DB 0F0H,0F0H,0E0H,0C0H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,001H,003H,003H
 DB 002H,003H,001H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,0F0H,0F8H,0FCH,0FCH
 DB 0FCH,07CH,0F8H,0F0H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,03CH,07EH,0FFH,0FFH
 DB 0BFH,0DFH,07EH,03CH,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,00FH,01FH,03FH,03FH
 DB 02FH,037H,01FH,00FH,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,080H,0C0H,0C0H
 DB 0C0H,0C0H,080H,000H,000H,000H,000H,000H

; ------------------------------------------------------------
; Предметы, плоскость A000h
; Items, plane A000h
; ------------------------------------------------------------
GEMA:
 DB 000H,000H,000H,000H,007H,00FH,01EH,03CH
 DB 078H,078H,03CH,01EH,00FH,007H,000H,000H
 DB 000H,000H,000H,000H,0E0H,0F0H,078H,03CH
 DB 01EH,01EH,03CH,078H,0F0H,0E0H,000H,000H
 DB 000H,000H,000H,000H,007H,01FH,03CH,070H
 DB 070H,070H,070H,03CH,01FH,007H,000H,000H
 DB 000H,000H,000H,000H,0E0H,0F8H,03CH,00EH
 DB 00EH,00EH,00EH,03CH,0F8H,0E0H,000H,000H
 DB 000H,000H,007H,003H,00FH,003H,00FH,003H
 DB 003H,003H,003H,00FH,003H,00FH,003H,007H
 DB 000H,000H,0E0H,0C0H,0F0H,0C0H,0F0H,0C0H
 DB 0C0H,0C0H,0C0H,0F0H,0C0H,0F0H,0C0H,0E0H

; ------------------------------------------------------------
; Капля дрона
; Drone drop
; ------------------------------------------------------------
DROP_S:
 DB 000H,000H,000H,000H,000H,003H,007H,007H
 DB 007H,003H,001H,001H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,0C0H,0E0H,0E0H
 DB 0E0H,0C0H,080H,080H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,001H,001H
 DB 001H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,0F0H,0F8H,0F8H
 DB 0F8H,0F0H,060H,060H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,03CH,07EH,07EH
 DB 07EH,03CH,018H,018H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,00FH,01FH,01FH
 DB 01FH,00FH,006H,006H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,080H,080H
 DB 080H,000H,000H,000H,000H,000H,000H,000H

; ------------------------------------------------------------
; Предметы, плоскость C000h
; Items, plane C000h
; ------------------------------------------------------------
GEMC:
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,007H,01FH,03CH,070H
 DB 070H,070H,070H,03CH,01FH,007H,000H,000H
 DB 000H,000H,000H,000H,0E0H,0F8H,03CH,00EH
 DB 00EH,00EH,00EH,03CH,0F8H,0E0H,000H,000H
 DB 000H,000H,000H,000H,00FH,003H,000H,000H
 DB 003H,003H,000H,000H,003H,00FH,000H,000H
 DB 000H,000H,000H,000H,0F0H,0C0H,000H,000H
 DB 0C0H,0C0H,000H,000H,0C0H,0F0H,000H,000H

; ------------------------------------------------------------
; Ящик
; Crate
; ------------------------------------------------------------
BOXA:
 DB 0FFH,0FFH,0C0H,0C1H,0C1H,0C0H,0C1H,0C1H
 DB 0C0H,0C0H,0CCH,0CCH,0C7H,0C0H,0FFH,0FFH
 DB 0FFH,0FFH,003H,083H,083H,003H,083H,083H
 DB 0E3H,033H,033H,033H,0E3H,003H,0FFH,0FFH
BOXC:
 DB 000H,000H,000H,001H,001H,000H,001H,001H
 DB 000H,000H,00CH,00CH,007H,000H,000H,000H
 DB 000H,000H,000H,080H,080H,000H,080H,080H
 DB 0E0H,030H,030H,030H,0E0H,000H,000H,000H

; ------------------------------------------------------------
; Пустая картинка для стирания
; Blank picture for erasing
; ------------------------------------------------------------
ZERO:
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H

; ------------------------------------------------------------
; Звук броска
; Throw sound
; ------------------------------------------------------------
FXTHR:
 DB 02FH,004H,083H,006H,0C4H,009H,0A6H,00EH
 DB 000H,000H

; ------------------------------------------------------------
; Тексты главного меню
; Main menu texts
; ------------------------------------------------------------
TXT1:
 DB 0EBH,0D4H,02FH,02EH,01AH,00BH,00CH,02DH
 DB 00FH,012H,02BH,00FH,0FFH,0E3H,0C6H,00DH
 DB 01EH,01AH,00FH,02DH,015H,02BH,000H,00CH
 DB 02DH,00FH,00CH,019H,000H,00CH,02EH,01AH
 DB 00BH,00CH,019H,000H,025H,000H,026H,00FH
 DB 027H,0FFH,0E3H,0BBH,00CH,00CH,00FH,01AH
 DB 022H,000H,02BH,02DH,02BH,000H,02EH,01AH
 DB 019H,026H,00FH,02DH,000H,025H,000H,02EH
 DB 01AH,035H,029H,019H,015H,0FFH,0E3H,0B0H
 DB 00CH,015H,000H,00FH,018H,01EH,00FH,01CH
 DB 000H,025H,000H,02EH,00BH,02FH,02AH,00BH
 DB 0FFH,0EAH,09EH,012H,00BH,029H,017H,02BH
 DB 000H,02EH,01AH,019H,026H,00FH,02DH,0FFH
 DB 0E6H,020H,00CH,02DH,00FH,00CH,019H,000H
 DB 00CH,02EH,01AH,00BH,00CH,019H,000H,025H
 DB 000H,027H,00FH,01AH,019H,02BH,0FFH,0E4H
 DB 014H,00BH,00CH,01EH,019H,01AH,03AH,000H
 DB 02EH,00BH,00CH,00FH,02DH,000H,015H,00BH
 DB 017H,035H,033H,00BH,012H,019H,00CH,0FFH
 DB 0E6H,00BH,03BH,000H,00DH,016H,00BH,01FH
 DB 00EH,00FH,000H,020H,013H,00CH,00FH,000H
 DB 00DH,019H,00EH,013H,018H,011H,0FFH,0EAH
 DB 002H,003H,001H,003H,008H,000H,027H,019H
 DB 028H,000H,03CH,00DH,03DH,0FFH,000H
TXT2:
 DB 0E8H,0F0H,027H,00FH,01AH,019H,02BH,000H
 DB 02BH,000H,02EH,01AH,00FH,028H,017H,00FH
 DB 01EH,035H,0FFH,0E4H,0D8H,026H,019H,02DH
 DB 01EH,02BH,015H,0FFH,0E4H,0CFH,01AH,019H
 DB 026H,019H,01EH,000H,025H,000H,00DH,019H
 DB 026H,02BH,01AH,00BH,00FH,01EH,000H,015H
 DB 01AH,00FH,02EH,00FH,029H,0FFH,0E4H,0C0H
 DB 015H,019H,02DH,038H,032H,015H,00BH,0FFH
 DB 0E4H,0B7H,022H,019H,028H,02BH,01EH,000H
 DB 025H,000H,02EH,01AH,035H,027H,012H,02BH
 DB 000H,00DH,00CH,00FH,01AH,022H,02FH,0FFH
 DB 0E4H,0A8H,017H,00FH,01EH,00BH,01EH,00FH
 DB 02DH,036H,0FFH,0E4H,09FH,015H,02BH,028H
 DB 00BH,00FH,01EH,000H,02EH,01AH,035H,027H
 DB 02FH,032H,02BH,00FH,000H,017H,039H,032H
 DB 02BH,0FFH,0E4H,090H,028H,01AH,019H,012H
 DB 0FFH,0E4H,087H,02DH,00FH,01EH,00BH,00FH
 DB 01EH,000H,02BH,000H,01AH,019H,012H,039H
 DB 00FH,01EH,000H,015H,00BH,02EH,02DH,02BH
 DB 0FFH,0E4H,078H,017H,039H,032H,02BH,015H
 DB 0FFH,0E4H,06FH,019H,01EH,00DH,015H,00BH
 DB 015H,02BH,00CH,00BH,00FH,01EH,000H,025H
 DB 000H,02FH,00CH,00FH,01AH,012H,02BH,00DH
 DB 036H,0FFH,0E4H,060H,027H,00BH,02CH,015H
 DB 00BH,0FFH,0E4H,057H,002H,001H,001H,000H
 DB 019H,032H,015H,019H,00CH,0FFH,0E4H,04CH
 DB 033H,00BH,02CH,026H,00BH,0FFH,0E4H,043H
 DB 004H,001H,001H,000H,019H,032H,015H,019H
 DB 00CH,0FFH,0E4H,038H,033H,02EH,02BH,02DH
 DB 036H,015H,00BH,0FFH,0E4H,02FH,006H,001H
 DB 001H,000H,019H,032H,015H,019H,00CH,0FFH
 DB 0E4H,020H,039H,034H,02BH,015H,0FFH,0E4H
 DB 017H,00DH,038H,01AH,02EH,01AH,02BH,02AH
 DB 000H,02BH,02DH,02BH,000H,012H,019H,00CH
 DB 035H,02CH,000H,00CH,01AH,00BH,027H,0FFH
 DB 000H

; ------------------------------------------------------------
; Кадры танца 32x32
; 32x32 dance frames
; ------------------------------------------------------------
DANCE_S:
 DB 00FH,00FH,003H,003H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 0C0H,0C0H,0C0H,0C0H,0F0H,0F0H,03CH,03CH
 DB 0FFH,0FFH,0FFH,0FFH,0FFH,0FFH,0FFH,0FFH
 DB 003H,003H,003H,003H,00FH,00FH,03CH,03CH
 DB 0FFH,0FFH,0FFH,0FFH,0FFH,0FFH,0FFH,0FFH
 DB 0F0H,0F0H,0C0H,0C0H,000H,000H,000H,000H
 DB 03CH,03CH,03CH,03CH,0F0H,0F0H,0F0H,0F0H
 DB 003H,003H,00FH,00FH,00FH,00FH,03CH,03CH
 DB 03CH,03CH,03CH,03CH,000H,000H,000H,000H
 DB 0FFH,0FFH,03FH,03FH,0FFH,0FFH,0F3H,0F3H
 DB 0F3H,0F3H,0FFH,0FFH,003H,003H,003H,003H
 DB 0FFH,0FFH,0FCH,0FCH,0FFH,0FFH,033H,033H
 DB 033H,033H,0FFH,0FFH,0C0H,0C0H,0C0H,0C0H
 DB 0C0H,0C0H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 003H,003H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 0F0H,0F0H,0F0H,0F0H,03CH,03CH,03CH,03CH
 DB 0FFH,0FFH,0FFH,0FFH,0FFH,0FFH,0FFH,0FFH
 DB 00FH,00FH,00FH,00FH,03CH,03CH,03CH,03CH
 DB 0FFH,0FFH,0FFH,0FFH,0FFH,0FFH,0FFH,0FFH
 DB 0C0H,0C0H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 003H,003H,00FH,00FH,00FH,00FH,03CH,03CH
 DB 03CH,03CH,03CH,03CH,000H,000H,000H,000H
 DB 0FFH,0FFH,03FH,03FH,0FFH,0FFH,0F3H,0F3H
 DB 0F3H,0F3H,0FFH,0FFH,003H,003H,003H,003H
 DB 0FFH,0FFH,0FCH,0FCH,0FFH,0FFH,033H,033H
 DB 033H,033H,0FFH,0FFH,0C0H,0C0H,0C0H,0C0H
 DB 0C0H,0C0H,0F0H,0F0H,0F0H,0F0H,03CH,03CH
 DB 03CH,03CH,03CH,03CH,000H,000H,000H,000H
 DB 00FH,00FH,003H,003H,000H,000H,000H,000H
 DB 03CH,03CH,03CH,03CH,00FH,00FH,00FH,00FH
 DB 0C0H,0C0H,0C0H,0C0H,0F0H,0F0H,03CH,03CH
 DB 0FFH,0FFH,0FFH,0FFH,0FFH,0FFH,0FFH,0FFH
 DB 003H,003H,003H,003H,00FH,00FH,03CH,03CH
 DB 0FFH,0FFH,0FFH,0FFH,0FFH,0FFH,0FFH,0FFH
 DB 0F0H,0F0H,0C0H,0C0H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 003H,003H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 0FFH,0FFH,03FH,03FH,0FFH,0FFH,0F3H,0F3H
 DB 0F3H,0F3H,0FFH,0FFH,003H,003H,003H,003H
 DB 0FFH,0FFH,0FCH,0FCH,0FFH,0FFH,033H,033H
 DB 033H,033H,0FFH,0FFH,0C0H,0C0H,0C0H,0C0H
 DB 0C0H,0C0H,0F0H,0F0H,0F0H,0F0H,03CH,03CH
 DB 03CH,03CH,03CH,03CH,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 03CH,03CH,03CH,03CH,00FH,00FH,00FH,00FH
 DB 0FFH,0FFH,03CH,03CH,03CH,03CH,03CH,03CH
 DB 0FFH,0FFH,0FFH,0FFH,0FFH,0FFH,0FFH,0FFH
 DB 03FH,03FH,03CH,03CH,03CH,03CH,03CH,03CH
 DB 0FFH,0FFH,0FFH,0FFH,0FFH,0FFH,0FFH,0FFH
 DB 0C0H,0C0H,000H,000H,000H,000H,000H,000H
 DB 03CH,03CH,03CH,03CH,0F0H,0F0H,0F0H,0F0H
 DB 003H,003H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 0FFH,0FFH,03FH,03FH,0FFH,0FFH,0F3H,0F3H
 DB 0F3H,0F3H,0FFH,0FFH,003H,003H,003H,003H
 DB 0FFH,0FFH,0FCH,0FCH,0FFH,0FFH,033H,033H
 DB 033H,033H,0FFH,0FFH,0C0H,0C0H,0C0H,0C0H
 DB 0C0H,0C0H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H

; ------------------------------------------------------------
; Призовая картинка, RLE: счетчик, байт ... 0
; Prize picture, RLE: count, byte ... 0
; ------------------------------------------------------------
PIC:
 DB 038H,0FFH,07BH,000H,001H,060H,04CH,000H
 DB 038H,0FFH,052H,000H,005H,0E0H,005H,000H
 DB 001H,003H,00BH,000H,001H,018H,05FH,000H
 DB 038H,0FFH,061H,000H,001H,0C0H,004H,000H
 DB 001H,060H,061H,000H,038H,0FFH,008H,000H
 DB 00CH,003H,0A9H,000H,001H,0C0H,00AH,000H
 DB 038H,0FFH,008H,003H,008H,0C3H,004H,0FFH
 DB 004H,000H,010H,003H,032H,000H,005H,00EH
 DB 055H,000H,00CH,030H,002H,03FH,006H,000H
 DB 04CH,0FFH,004H,03FH,010H,0FFH,078H,000H
 DB 001H,001H,013H,000H,00CH,030H,002H,0F0H
 DB 006H,000H,054H,0FFH,008H,0FCH,004H,0FFH
 DB 008H,03FH,04CH,000H,001H,001H,021H,000H
 DB 002H,038H,001H,0B8H,002H,038H,00FH,000H
 DB 001H,003H,001H,000H,006H,030H,002H,03FH
 DB 004H,030H,002H,03FH,006H,000H,054H,0FFH
 DB 008H,03CH,004H,0FFH,008H,0C0H,01FH,000H
 DB 005H,038H,01BH,000H,005H,00EH,008H,000H
 DB 001H,080H,03DH,000H,002H,0C0H,004H,030H
 DB 002H,0C0H,006H,000H,038H,0FFH,010H,0FCH
 DB 004H,0FFH,004H,0C0H,004H,0FCH,008H,03CH
 DB 004H,0FCH,042H,000H,001H,030H,00CH,000H
 DB 001H,018H,001H,001H,03BH,000H,004H,030H
 DB 002H,03CH,002H,033H,006H,030H,006H,000H
 DB 038H,0FFH,008H,000H,008H,03CH,004H,0FCH
 DB 04CH,000H,005H,01CH,013H,000H,001H,080H
 DB 03BH,000H,005H,030H,001H,038H,002H,030H
 DB 002H,0F0H,004H,030H,006H,000H,00DH,0FFH
 DB 003H,0BBH,001H,083H,003H,0BBH,024H,0FFH
 DB 031H,000H,005H,038H,04FH,000H,001H,003H
 DB 011H,000H,005H,0E0H,018H,000H,002H,00FH
 DB 002H,030H,001H,000H,001H,0C0H,002H,003H
 DB 002H,000H,002H,030H,002H,00FH,006H,000H
 DB 00DH,0FFH,002H,0BBH,001H,083H,003H,0BBH
 DB 001H,0C7H,017H,0FFH,00DH,0F0H,017H,000H
 DB 005H,003H,036H,000H,001H,006H,024H,000H
 DB 001H,018H,012H,000H,001H,003H,029H,000H
 DB 002H,0C0H,004H,030H,002H,0C0H,004H,030H
 DB 001H,0F0H,001H,0C0H,006H,000H,00DH,0FFH
 DB 003H,0ABH,001H,0C7H,003H,0ABH,017H,0FFH
 DB 024H,000H,005H,080H,005H,007H,013H,000H
 DB 005H,003H,00AH,000H,005H,0E0H,00DH,000H
 DB 001H,008H,034H,000H,005H,038H,039H,000H
 DB 00DH,0FFH,003H,0BBH,002H,0ABH,001H,093H
 DB 001H,0BBH,017H,0FFH,007H,000H,00AH,00FH
 DB 017H,000H,005H,070H,014H,000H,005H,080H
 DB 005H,000H,005H,0E0H,04DH,000H,005H,070H
 DB 007H,000H,001H,030H,013H,000H,001H,0C0H
 DB 017H,000H,00DH,0FFH,002H,0BBH,001H,09BH
 DB 001H,0ABH,001H,0B3H,002H,0BBH,017H,0FFH
 DB 007H,000H,00AH,0FFH,05FH,000H,001H,001H
 DB 002H,003H,002H,007H,007H,00FH,002H,007H
 DB 002H,003H,001H,001H,040H,000H,006H,030H
 DB 004H,033H,002H,03CH,002H,030H,006H,000H
 DB 02BH,0FFH,007H,000H,00AH,0FFH,05BH,000H
 DB 001H,007H,001H,01FH,001H,07FH,013H,0FFH
 DB 001H,07FH,001H,01FH,001H,007H,03CH,000H
 DB 00AH,030H,002H,0F0H,002H,030H,004H,000H
 DB 001H,001H,001H,000H,00DH,0FFH,006H,0BBH
 DB 001H,083H,017H,0FFH,007H,000H,00AH,0FFH
 DB 05BH,000H,001H,0F0H,001H,0FCH,015H,0FFH
 DB 001H,0FCH,001H,0F0H,03CH,000H,004H,030H
 DB 002H,03FH,005H,030H,001H,031H,002H,00FH
 DB 004H,000H,001H,080H,001H,000H,00DH,0FFH
 DB 003H,0BFH,001H,087H,002H,0BBH,001H,087H
 DB 017H,0FFH,007H,000H,00AH,0FFH,03CH,000H
 DB 005H,00EH,01DH,000H,001H,080H,001H,0C0H
 DB 002H,0E0H,002H,0F0H,007H,0F8H,002H,0F0H
 DB 002H,0E0H,001H,0C0H,001H,080H,03FH,000H
 DB 004H,030H,002H,0F0H,005H,030H,001H,0B0H
 DB 002H,0C0H,006H,000H,00DH,0FFH,001H,0C7H
 DB 005H,0BBH,001H,0C7H,017H,0FFH,007H,000H
 DB 00AH,0F8H,09EH,000H,005H,00EH,00DH,000H
 DB 002H,00FH,00AH,030H,002H,00FH,006H,000H
 DB 00DH,0FFH,001H,087H,002H,0BBH,001H,087H
 DB 002H,0BFH,001H,083H,017H,0FFH,0C1H,000H
 DB 002H,0C0H,002H,030H,006H,000H,002H,030H
 DB 002H,0C0H,003H,000H,001H,0C0H,002H,000H
 DB 00DH,0FFH,001H,083H,002H,0BFH,001H,087H
 DB 002H,0BFH,001H,083H,017H,0FFH,00DH,007H
 DB 013H,000H,005H,0E0H,006H,000H,005H,001H
 DB 067H,000H,001H,030H,029H,000H,00CH,003H
 DB 002H,03FH,006H,000H,00DH,0FFH,001H,0BBH
 DB 005H,0DBH,001H,0E3H,024H,0FFH,01EH,000H
 DB 005H,0C0H,02DH,000H,005H,007H,04FH,000H
 DB 001H,003H,01AH,000H,001H,006H,002H,0F0H
 DB 006H,000H,038H,0FFH,055H,000H,001H,006H
 DB 008H,000H,001H,0C0H,001H,006H,054H,000H
 DB 002H,03FH,004H,030H,002H,03FH,004H,030H
 DB 002H,03FH,006H,000H,038H,0FFH,008H,000H
 DB 008H,0F0H,004H,0FFH,045H,000H,001H,00CH
 DB 05AH,000H,002H,0F0H,004H,000H,002H,0C0H
 DB 003H,000H,001H,0C0H,002H,0F0H,006H,000H
 DB 04CH,0FFH,004H,00FH,010H,0FFH,036H,000H
 DB 005H,007H,041H,000H,005H,0E0H,00BH,000H
 DB 006H,030H,002H,03FH,004H,030H,002H,03FH
 DB 006H,000H,060H,0FFH,008H,00FH,057H,000H
 DB 001H,001H,001H,007H,001H,00FH,001H,01FH
 DB 001H,03FH,001H,07FH,001H,080H,02CH,000H
 DB 002H,0C0H,004H,030H,002H,0C0H,003H,000H
 DB 001H,003H,002H,000H,054H,0FFH,008H,00FH
 DB 004H,0FFH,008H,0F0H,055H,000H,001H,00FH
 DB 001H,07FH,006H,0FFH,001H,03FH,001H,007H
 DB 001H,001H,024H,000H,002H,00FH,002H,030H
 DB 002H,000H,002H,00FH,006H,030H,006H,000H
 DB 04CH,0FFH,004H,0F0H,004H,0FFH,008H,00FH
 DB 004H,0FFH,05DH,000H,001H,0F8H,00BH,0FFH
 DB 001H,03FH,001H,01FH,001H,00FH,002H,007H
 DB 001H,003H,002H,001H,00FH,000H,002H,001H
 DB 001H,003H,002H,007H,001H,008H,006H,000H
 DB 002H,0C0H,004H,030H,002H,0F0H,006H,030H
 DB 006H,000H,038H,0FFH,008H,000H,008H,00FH
 DB 004H,0FFH,073H,000H,001H,0C0H,001H,0F0H
 DB 001H,0F8H,001H,0FCH,001H,0FEH,010H,0FFH
 DB 009H,07FH,002H,0FFH,001H,0FEH,001H,0FCH
 DB 003H,0F8H,002H,038H,01AH,000H,038H,0FFH
 DB 051H,000H,001H,0C0H,022H,000H,001H,060H
 DB 018H,000H,001H,080H,002H,0C0H,002H,0E0H
 DB 003H,0F0H,006H,0F8H,001H,0FCH,002H,0F8H
 DB 003H,0F0H,002H,0E0H,002H,0C0H,001H,080H
 DB 022H,000H,038H,0FFH,06EH,000H,001H,003H
 DB 010H,000H,005H,00EH,044H,000H,038H,0FFH
 DB 06FH,000H,001H,060H,035H,000H,001H,018H
 DB 0FFH,000H,0ADH,000H,005H,0E0H,005H,000H
 DB 001H,003H,00BH,000H,001H,018H,0F8H,000H
 DB 001H,0C0H,004H,000H,001H,060H,0EBH,000H
 DB 005H,001H,0FBH,000H,005H,0C0H,05DH,000H
 DB 00CH,030H,002H,03FH,0F2H,000H,00CH,030H
 DB 002H,0F0H,0F0H,000H,001H,003H,001H,000H
 DB 006H,030H,002H,03FH,004H,030H,002H,03FH
 DB 08DH,000H,005H,038H,01BH,000H,005H,00EH
 DB 015H,000H,005H,038H,02CH,000H,002H,0C0H
 DB 004H,030H,002H,0C0H,0B5H,000H,001H,018H
 DB 005H,000H,005H,0E0H,032H,000H,004H,030H
 DB 002H,03CH,002H,033H,006H,030H,081H,000H
 DB 005H,001H,018H,000H,005H,01CH,04FH,000H
 DB 005H,030H,001H,038H,002H,030H,002H,0F0H
 DB 004H,030H,05EH,000H,005H,01CH,00CH,000H
 DB 005H,038H,00DH,000H,005H,0C0H,012H,000H
 DB 002H,001H,00EH,000H,001H,003H,007H,00FH
 DB 001H,001H,012H,000H,001H,003H,011H,000H
 DB 005H,0E0H,018H,000H,002H,00FH,002H,030H
 DB 001H,000H,001H,0C0H,002H,003H,002H,000H
 DB 002H,030H,002H,00FH,031H,000H,017H,00FH
 DB 005H,01CH,008H,000H,005H,003H,036H,000H
 DB 001H,006H,002H,000H,001H,040H,001H,07FH
 DB 006H,0FFH,001H,07FH,001H,03FH,001H,01FH
 DB 001H,00FH,001H,007H,003H,003H,003H,007H
 DB 001H,01FH,001H,07FH,009H,0FFH,001H,07FH
 DB 001H,00FH,002H,003H,001H,019H,002H,001H
 DB 002H,003H,001H,007H,001H,00FH,002H,01FH
 DB 001H,03FH,001H,07FH,001H,03FH,002H,01FH
 DB 001H,00FH,001H,004H,003H,000H,001H,003H
 DB 029H,000H,002H,0C0H,004H,030H,002H,0C0H
 DB 004H,030H,001H,0F0H,001H,0C0H,031H,000H
 DB 017H,0FFH,00DH,000H,005H,080H,005H,007H
 DB 01AH,000H,002H,001H,002H,003H,002H,007H
 DB 001H,00FH,001H,000H,005H,0E0H,001H,003H
 DB 003H,007H,005H,003H,003H,001H,001H,003H
 DB 001H,00FH,02FH,0FFH,001H,0E0H,004H,000H
 DB 005H,038H,013H,000H,005H,001H,04CH,000H
 DB 021H,0FFH,007H,000H,005H,070H,00BH,000H
 DB 002H,001H,002H,003H,002H,007H,002H,00FH
 DB 002H,01FH,002H,03FH,002H,07FH,009H,0FFH
 DB 001H,0E0H,002H,000H,001H,020H,001H,070H
 DB 001H,0FCH,001H,0FEH,03DH,0FFH,001H,07FH
 DB 006H,03FH,007H,07FH,001H,071H,00DH,000H
 DB 005H,0C0H,04CH,000H,021H,0FFH,007H,000H
 DB 005H,0E0H,005H,000H,002H,03FH,002H,07FH
 DB 019H,0FFH,005H,000H,002H,001H,001H,003H
 DB 001H,0C3H,043H,0FFH,001H,0FCH,001H,0F8H
 DB 001H,0F0H,001H,0E0H,001H,0C0H,001H,080H
 DB 020H,000H,006H,030H,004H,033H,002H,03CH
 DB 002H,030H,031H,000H,021H,0FFH,011H,03FH
 DB 01DH,0FFH,002H,07FH,04AH,0FFH,002H,01FH
 DB 002H,00FH,002H,007H,002H,003H,002H,001H
 DB 01CH,000H,00AH,030H,002H,0F0H,002H,030H
 DB 031H,000H,021H,0FFH,011H,0FEH,01DH,0FFH
 DB 001H,0C0H,003H,0E0H,002H,0F0H,002H,0F8H
 DB 04AH,0FFH,002H,0FEH,002H,0FCH,01CH,000H
 DB 004H,030H,002H,03FH,005H,030H,001H,031H
 DB 002H,00FH,031H,000H,021H,0FFH,011H,000H
 DB 002H,0FEH,01BH,0FFH,002H,00EH,001H,00FH
 DB 001H,003H,001H,007H,001H,00FH,001H,01FH
 DB 001H,03FH,043H,0FFH,001H,0C1H,001H,0C0H
 DB 002H,080H,023H,000H,004H,030H,002H,0F0H
 DB 005H,030H,001H,0B0H,002H,0C0H,031H,000H
 DB 021H,0FFH,015H,000H,002H,080H,002H,0C0H
 DB 002H,0E0H,002H,0F0H,002H,0F8H,002H,0FCH
 DB 002H,0FEH,00BH,0FFH,001H,000H,001H,080H
 DB 001H,0F0H,006H,0FEH,006H,0FCH,001H,0FEH
 DB 03DH,0FFH,001H,03FH,001H,01FH,001H,007H
 DB 001H,002H,00FH,000H,005H,00EH,00DH,000H
 DB 002H,00FH,00AH,030H,002H,00FH,031H,000H
 DB 017H,0FFH,00AH,080H,025H,000H,002H,080H
 DB 002H,0C0H,002H,0E0H,002H,0F0H,001H,0F8H
 DB 010H,000H,001H,007H,02FH,0FFH,001H,0E0H
 DB 001H,0C0H,003H,080H,005H,0C0H,003H,0E0H
 DB 001H,0C0H,001H,080H,023H,000H,002H,0C0H
 DB 002H,030H,006H,000H,002H,030H,002H,0C0H
 DB 003H,000H,001H,0C0H,02DH,000H,017H,0F8H
 DB 009H,000H,005H,0E0H,006H,000H,005H,001H
 DB 02EH,000H,001H,020H,001H,0F0H,001H,0F8H
 DB 001H,0FCH,001H,0FEH,002H,0FCH,001H,0F8H
 DB 002H,0F0H,001H,0E0H,002H,0C0H,003H,087H
 DB 002H,0C7H,001H,0F0H,001H,0FEH,009H,0FFH
 DB 001H,0FEH,001H,0F8H,003H,0E0H,003H,0C0H
 DB 001H,0E0H,001H,0F0H,001H,0F8H,001H,0FCH
 DB 001H,0FEH,006H,0FFH,001H,0FEH,001H,002H
 DB 007H,000H,001H,030H,029H,000H,00CH,003H
 DB 002H,03FH,05CH,000H,005H,0C0H,02DH,000H
 DB 005H,007H,010H,000H,001H,080H,003H,0F0H
 DB 003H,0F8H,001H,0E0H,001H,080H,00EH,000H
 DB 002H,080H,005H,003H,03CH,000H,001H,006H
 DB 002H,0F0H,09CH,000H,001H,0C0H,001H,006H
 DB 01EH,000H,005H,080H,031H,000H,002H,03FH
 DB 004H,030H,002H,03FH,004H,030H,002H,03FH
 DB 097H,000H,001H,00CH,05AH,000H,002H,0F0H
 DB 004H,000H,002H,0C0H,003H,000H,001H,0C0H
 DB 002H,0F0H,09CH,000H,005H,007H,051H,000H
 DB 006H,030H,002H,03FH,004H,030H,002H,03FH
 DB 0C5H,000H,001H,001H,001H,007H,001H,00FH
 DB 001H,01FH,001H,03FH,001H,07FH,001H,080H
 DB 02CH,000H,002H,0C0H,004H,030H,002H,0C0H
 DB 0C3H,000H,001H,00FH,001H,07FH,006H,0FFH
 DB 001H,03FH,001H,007H,001H,001H,024H,000H
 DB 002H,00FH,002H,030H,002H,000H,002H,00FH
 DB 006H,030H,0C3H,000H,001H,0F8H,00BH,0FFH
 DB 001H,03FH,001H,01FH,001H,00FH,002H,007H
 DB 001H,003H,002H,001H,00FH,000H,002H,001H
 DB 001H,003H,002H,007H,001H,008H,006H,000H
 DB 002H,0C0H,004H,030H,002H,0F0H,006H,030H
 DB 0C5H,000H,001H,0C0H,001H,0F0H,001H,0F8H
 DB 001H,0FCH,001H,0FEH,010H,0FFH,009H,07FH
 DB 002H,0FFH,001H,0FEH,001H,0FCH,003H,0F8H
 DB 002H,038H,0C6H,000H,001H,060H,018H,000H
 DB 001H,080H,002H,0C0H,002H,0E0H,003H,0F0H
 DB 009H,0F8H,003H,0F0H,002H,0E0H,002H,0C0H
 DB 001H,080H,0C8H,000H,001H,003H,010H,000H
 DB 005H,00EH,0FFH,000H,07DH,000H,058H,0FFH
 DB 001H,03FH,035H,0FFH,001H,0F3H,039H,0FFH
 DB 038H,000H,0C8H,0FFH,038H,000H,090H,0FFH
 DB 001H,0CFH,037H,0FFH,038H,000H,0C8H,0FFH
 DB 028H,000H,004H,003H,00CH,000H,033H,0FFH
 DB 001H,0F7H,001H,0F9H,001H,0F8H,001H,0FCH
 DB 001H,0FEH,022H,0FFH,005H,0F1H,069H,0FFH
 DB 028H,000H,004H,0FFH,00CH,03FH,035H,0FFH
 DB 001H,03FH,001H,00FH,001H,003H,002H,000H
 DB 001H,080H,002H,0C0H,001H,0E0H,002H,0F0H
 DB 001H,0F8H,001H,0FCH,002H,0FEH,033H,0FFH
 DB 001H,03FH,050H,0FFH,028H,000H,004H,0FCH
 DB 00CH,0C0H,037H,0FFH,001H,0FEH,001H,070H
 DB 008H,000H,001H,001H,002H,003H,001H,007H
 DB 002H,08FH,001H,0DFH,056H,0FFH,005H,0C7H
 DB 025H,0FFH,028H,000H,010H,03FH,034H,0FFH
 DB 001H,0FCH,001H,0E0H,001H,081H,001H,003H
 DB 002H,007H,001H,00FH,002H,01FH,001H,03FH
 DB 002H,07FH,027H,0FFH,001H,0F3H,007H,0FFH
 DB 005H,0F1H,015H,0FFH,005H,0C7H,03AH,0FFH
 DB 028H,000H,004H,0FFH,00CH,0C0H,033H,0FFH
 DB 001H,07FH,094H,0FFH,028H,000H,004H,0C0H
 DB 00CH,000H,060H,0FFH,005H,0E3H,063H,0FFH
 DB 038H,000H,020H,0FFH,005H,0E3H,033H,0FFH
 DB 001H,0F3H,001H,0FFH,002H,0FEH,00AH,0FFH
 DB 001H,09FH,003H,0FFH,001H,0FCH,007H,0F0H
 DB 001H,0FEH,055H,0FFH,02BH,000H,00DH,00FH
 DB 00AH,0FFH,005H,0E3H,008H,0FFH,005H,0FCH
 DB 039H,0FFH,001H,0BFH,001H,080H,006H,000H
 DB 001H,080H,001H,0C0H,001H,0E0H,001H,0F0H
 DB 001H,0F8H,003H,0FCH,003H,0F8H,001H,0E0H
 DB 001H,080H,009H,000H,001H,080H,001H,0F0H
 DB 002H,0FCH,001H,0FEH,001H,0F2H,001H,0FEH
 DB 002H,0FCH,001H,0F8H,001H,0F0H,002H,0E0H
 DB 001H,0C0H,001H,080H,001H,0C0H,002H,0E0H
 DB 001H,0F0H,001H,0FBH,041H,0FFH,02BH,000H
 DB 024H,0FFH,005H,07FH,005H,0F8H,013H,0FFH
 DB 005H,0FCH,002H,0FFH,002H,0FEH,002H,0FCH
 DB 002H,0F8H,001H,0F0H,001H,0FFH,005H,01FH
 DB 001H,0FCH,003H,0F8H,005H,0FCH,003H,0FEH
 DB 001H,0FCH,001H,0F8H,02FH,000H,001H,01FH
 DB 01CH,0FFH,005H,0FEH,021H,0FFH,02BH,000H
 DB 017H,0FFH,00AH,000H,017H,0FFH,002H,0FEH
 DB 002H,0FCH,002H,0F8H,002H,0F0H,001H,0E0H
 DB 001H,060H,002H,040H,007H,000H,004H,0E0H
 DB 003H,0FFH,001H,0DFH,001H,08FH,001H,003H
 DB 001H,001H,03DH,000H,001H,080H,006H,0C0H
 DB 007H,080H,001H,08EH,00DH,0FFH,005H,03FH
 DB 021H,0FFH,02BH,000H,017H,0FFH,00AH,000H
 DB 007H,0FFH,005H,01FH,005H,0FFH,002H,0C0H
 DB 002H,080H,019H,000H,005H,0FFH,002H,0FEH
 DB 001H,0FCH,001H,03CH,018H,000H,001H,001H
 DB 002H,003H,002H,007H,007H,00FH,002H,007H
 DB 002H,003H,001H,001H,01AH,000H,001H,003H
 DB 001H,007H,001H,00FH,001H,01FH,001H,03FH
 DB 001H,07FH,034H,0FFH,02BH,000H,017H,0FFH
 DB 00AH,000H,011H,0C0H,01DH,000H,002H,080H
 DB 01BH,000H,001H,007H,001H,01FH,001H,07FH
 DB 013H,0FFH,001H,07FH,001H,01FH,001H,007H
 DB 016H,000H,002H,0E0H,002H,0F0H,002H,0F8H
 DB 002H,0FCH,002H,0FEH,030H,0FFH,02BH,000H
 DB 017H,0FFH,00AH,000H,011H,001H,01DH,000H
 DB 001H,03FH,003H,01FH,002H,00FH,002H,007H
 DB 015H,000H,001H,0F0H,001H,0FCH,015H,0FFH
 DB 001H,0FCH,001H,0F0H,01CH,000H,002H,001H
 DB 002H,003H,030H,0FFH,02BH,000H,017H,0FFH
 DB 00AH,000H,011H,0FFH,002H,001H,01BH,000H
 DB 002H,0F1H,001H,0F0H,001H,0FCH,001H,0F8H
 DB 001H,0F0H,001H,0E0H,001H,0C0H,018H,000H
 DB 001H,080H,001H,0C0H,002H,0E0H,002H,0F0H
 DB 007H,0F8H,002H,0F0H,002H,0E0H,001H,0C0H
 DB 001H,080H,018H,000H,001H,03EH,001H,03FH
 DB 002H,07FH,037H,0FFH,02BH,000H,017H,0FFH
 DB 00AH,000H,015H,0FFH,002H,07FH,002H,03FH
 DB 002H,01FH,002H,00FH,002H,007H,002H,003H
 DB 002H,001H,00BH,000H,001H,0FFH,001H,07FH
 DB 001H,00FH,006H,001H,006H,003H,001H,001H
 DB 03DH,000H,001H,0C0H,001H,0E0H,001H,0F8H
 DB 001H,0FDH,00CH,0FFH,001H,0F3H,028H,0FFH
 DB 02BH,000H,017H,0FFH,00AH,07FH,025H,0FFH
 DB 002H,07FH,002H,03FH,002H,01FH,002H,00FH
 DB 001H,007H,010H,0FFH,001H,0F8H,02FH,000H
 DB 001H,01FH,001H,03FH,003H,07FH,003H,03FH
 DB 001H,03CH,001H,03FH,003H,01FH,001H,03FH
 DB 001H,07FH,037H,0FFH,02BH,000H,00DH,0F8H
 DB 013H,0FFH,005H,01FH,006H,0FFH,005H,0FEH
 DB 02EH,0FFH,001H,0DFH,001H,00FH,001H,007H
 DB 001H,003H,001H,001H,002H,003H,001H,007H
 DB 002H,00FH,001H,01FH,002H,03FH,003H,07FH
 DB 002H,03FH,001H,00FH,001H,001H,009H,000H
 DB 001H,001H,001H,007H,003H,01FH,003H,03FH
 DB 001H,01FH,001H,00FH,001H,007H,001H,003H
 DB 001H,001H,006H,000H,001H,001H,001H,0FDH
 DB 01DH,0FFH,001H,0CFH,027H,0FFH,038H,000H
 DB 01EH,0FFH,005H,03FH,02DH,0FFH,005H,0F8H
 DB 007H,0FFH,001H,0E7H,008H,0FFH,001H,07FH
 DB 003H,00FH,003H,007H,001H,01FH,001H,07FH
 DB 00EH,0FFH,002H,07FH,005H,0FCH,02DH,0FFH
 DB 001H,0F9H,017H,0FFH,038H,000H,07EH,0FFH
 DB 005H,07FH,045H,0FFH,038H,000H,052H,0FFH
 DB 001H,09FH,061H,0FFH,001H,0FCH,013H,0FFH
 DB 028H,000H,004H,0FFH,00CH,00FH,03CH,0FFH
 DB 001H,0EFH,001H,0F3H,001H,0F0H,001H,0F8H
 DB 001H,0FCH,002H,0FEH,03FH,0FFH,001H,0CFH
 DB 021H,0FFH,005H,01FH,01FH,0FFH,028H,000H
 DB 004H,0FFH,00CH,0F0H,03FH,0FFH,001H,03FH
 DB 001H,007H,001H,001H,002H,000H,002H,080H
 DB 001H,0C0H,001H,0E0H,002H,0F0H,001H,0F8H
 DB 002H,0FCH,001H,0FEH,075H,0FFH,001H,0FEH
 DB 004H,0FFH,028H,000H,010H,00FH,041H,0FFH
 DB 001H,0FEH,001H,070H,008H,000H,001H,001H
 DB 002H,003H,001H,007H,002H,08FH,001H,0DFH
 DB 060H,0FFH,001H,0FBH,010H,0FFH,001H,07FH
 DB 004H,0FFH,028H,000H,004H,0FFH,00CH,0F0H
 DB 03EH,0FFH,001H,0FCH,001H,0E0H,001H,081H
 DB 001H,003H,002H,007H,001H,00FH,002H,01FH
 DB 001H,03FH,002H,07FH,07EH,0FFH,028H,000H
 DB 004H,0F0H,00CH,000H,03DH,0FFH,001H,07FH
 DB 079H,0FFH,001H,0E7H,010H,0FFH,038H,000H
 DB 0C8H,0FFH,038H,000H,058H,0FFH,001H,03FH
 DB 06FH,0FFH,038H,000H,0FCH,0FFH,004H,000H
 DB 002H,07FH,001H,03FH,002H,01FH,001H,00FH
 DB 001H,007H,002H,003H,001H,001H,04EH,000H
 DB 001H,0C0H,035H,000H,001H,00CH,039H,000H
 DB 034H,0FFH,004H,000H,00CH,0FFH,001H,07FH
 DB 002H,03FH,001H,01FH,001H,00FH,002H,007H
 DB 001H,003H,002H,001H,03CH,000H,005H,0E0H
 DB 071H,000H,034H,0FFH,004H,000H,017H,0FFH
 DB 002H,07FH,001H,03FH,002H,01FH,001H,00FH
 DB 001H,007H,002H,003H,001H,001H,06FH,000H
 DB 001H,030H,037H,000H,034H,0FFH,004H,000H
 DB 023H,0FFH,001H,07FH,002H,03FH,001H,01FH
 DB 002H,00FH,001H,007H,001H,003H,002H,001H
 DB 025H,000H,005H,001H,071H,000H,034H,0FFH
 DB 004H,000H,02EH,0FFH,002H,07FH,001H,03FH
 DB 002H,01FH,001H,00FH,002H,007H,001H,003H
 DB 001H,001H,01AH,000H,005H,0C0H,071H,000H
 DB 034H,0FFH,004H,03FH,01CH,0FFH,008H,0FCH
 DB 016H,0FFH,001H,07FH,002H,03FH,001H,01FH
 DB 002H,00FH,001H,007H,001H,003H,002H,001H
 DB 033H,000H,001H,0C0H,050H,000H,034H,0FFH
 DB 004H,0C0H,01CH,0FFH,008H,03FH,01DH,0FFH
 DB 001H,0FEH,002H,0FCH,001H,0F8H,002H,070H
 DB 001H,020H,080H,000H,034H,0FFH,004H,03FH
 DB 01CH,0FFH,008H,0C3H,012H,0FFH,001H,0FEH
 DB 001H,0FCH,002H,0F8H,001H,0F0H,002H,0E0H
 DB 001H,0C0H,002H,080H,00FH,000H,005H,038H
 DB 013H,000H,001H,00CH,007H,000H,005H,00EH
 DB 054H,000H,034H,0FFH,004H,0C0H,02AH,0FFH
 DB 001H,0FEH,002H,0FCH,001H,0F8H,002H,0F0H
 DB 001H,0E0H,002H,0C0H,001H,080H,049H,000H
 DB 005H,0E0H,046H,000H,034H,0FFH,004H,000H
 DB 01EH,0FFH,002H,0FEH,001H,0FCH,002H,0F8H
 DB 001H,0F0H,002H,0E0H,001H,0C0H,002H,080H
 DB 01AH,000H,005H,001H,018H,000H,005H,01CH
 DB 063H,000H,034H,0FFH,004H,000H,013H,0FFH
 DB 001H,0FEH,002H,0FCH,001H,0F8H,002H,0F0H
 DB 001H,0E0H,002H,0C0H,001H,080H,014H,000H
 DB 005H,038H,00DH,000H,005H,0C0H,010H,000H
 DB 001H,00CH,00DH,000H,001H,060H,030H,000H
 DB 005H,0E0H,02CH,000H,02BH,0FFH,009H,0F0H
 DB 004H,000H,00AH,0F0H,005H,0E0H,001H,0C0H
 DB 001H,080H,006H,000H,005H,003H,05CH,000H
 DB 001H,00CH,04FH,000H,02BH,0FFH,024H,000H
 DB 005H,080H,005H,007H,022H,000H,005H,0E0H
 DB 042H,000H,005H,038H,039H,000H,02BH,0FFH
 DB 028H,000H,005H,070H,01EH,000H,005H,0E0H
 DB 017H,000H,001H,001H,001H,003H,002H,007H
 DB 001H,00FH,002H,01FH,002H,03FH,004H,07FH
 DB 009H,0FFH,004H,07FH,002H,03FH,002H,01FH
 DB 001H,00FH,002H,007H,001H,003H,001H,001H
 DB 013H,000H,005H,070H,033H,000H,02BH,0FFH
 DB 062H,000H,001H,003H,001H,00FH,001H,01FH
 DB 001H,07FH,00AH,0FFH,001H,0FEH,002H,0FCH
 DB 002H,0F8H,007H,0F0H,002H,0F8H,002H,0FCH
 DB 001H,0FEH,00AH,0FFH,001H,07FH,001H,01FH
 DB 001H,00FH,001H,003H,046H,000H,02BH,0FFH
 DB 021H,000H,012H,03FH,02DH,000H,001H,00FH
 DB 00BH,0FFH,001H,0F8H,001H,0E0H,001H,080H
 DB 013H,000H,001H,080H,001H,0E0H,001H,0F8H
 DB 00BH,0FFH,001H,00FH,044H,000H,02BH,0FFH
 DB 021H,000H,012H,0FEH,02DH,000H,001H,0F8H
 DB 00BH,0FFH,001H,00FH,001H,003H,015H,000H
 DB 001H,003H,001H,00FH,00BH,0FFH,001H,0F8H
 DB 044H,000H,02BH,0FFH,04DH,000H,005H,00EH
 DB 00FH,000H,001H,080H,001H,0E0H,001H,0F8H
 DB 001H,0FCH,00AH,0FFH,001H,07FH,001H,03FH
 DB 002H,01FH,002H,00FH,007H,007H,002H,00FH
 DB 002H,01FH,001H,03FH,001H,07FH,00AH,0FFH
 DB 001H,0FCH,001H,0F8H,001H,0E0H,001H,080H
 DB 045H,000H,02BH,0FFH,066H,000H,001H,080H
 DB 001H,0C0H,001H,0E0H,002H,0F0H,001H,0F8H
 DB 002H,0FCH,002H,0FEH,011H,0FFH,002H,0FEH
 DB 002H,0FCH,001H,0F8H,002H,0F0H,001H,0E0H
 DB 001H,0C0H,001H,080H,021H,000H,001H,00CH
 DB 002H,000H,005H,00EH,021H,000H,02BH,0FFH
 DB 017H,000H,001H,003H,001H,001H,05BH,000H
 DB 009H,080H,01AH,000H,001H,003H,03DH,000H
 DB 02BH,0FFH,009H,007H,004H,000H,00AH,007H
 DB 004H,0FFH,001H,07FH,002H,03FH,001H,01FH
 DB 001H,00FH,002H,0E7H,001H,0E3H,001H,0E1H
 DB 001H,0E0H,006H,000H,005H,001H,03BH,000H
 DB 005H,007H,03DH,000H,001H,030H,027H,000H
 DB 034H,0FFH,004H,000H,019H,0FFH,001H,07FH
 DB 002H,03FH,001H,01FH,001H,00FH,002H,0C7H
 DB 001H,0C3H,001H,0C1H,001H,0C0H,02DH,000H
 DB 005H,007H,007H,000H,001H,018H,053H,000H
 DB 001H,006H,017H,000H,034H,0FFH,004H,000H
 DB 024H,0FFH,001H,07FH,001H,03FH,002H,01FH
 DB 001H,00FH,002H,007H,001H,003H,001H,001H
 DB 09BH,000H,034H,0FFH,004H,000H,02FH,0FFH
 DB 001H,07FH,001H,03FH,002H,01FH,001H,00FH
 DB 001H,007H,002H,003H,001H,001H,01AH,000H
 DB 001H,060H,061H,000H,001H,003H,013H,000H
 DB 034H,0FFH,004H,00FH,03AH,0FFH,001H,07FH
 DB 001H,03FH,002H,01FH,001H,00FH,001H,007H
 DB 002H,003H,001H,001H,01BH,000H,005H,007H
 DB 01FH,000H,001H,030H,045H,000H,034H,0FFH
 DB 004H,0F0H,01CH,0FFH,008H,00FH,021H,0FFH
 DB 001H,07FH,001H,03FH,002H,01FH,001H,00FH
 DB 001H,007H,002H,003H,001H,001H,075H,000H
 DB 001H,001H,004H,000H,034H,0FFH,004H,00FH
 DB 01CH,0FFH,008H,0F0H,027H,0FFH,001H,0FEH
 DB 002H,0FCH,001H,0F8H,002H,070H,001H,020H
 DB 060H,000H,001H,004H,010H,000H,001H,080H
 DB 004H,000H,034H,0FFH,004H,0F0H,040H,0FFH
 DB 001H,0FEH,001H,0FCH,002H,0F8H,001H,0F0H
 DB 002H,0E0H,001H,0C0H,002H,080H,07EH,000H
 DB 034H,0FFH,004H,000H,031H,0FFH,002H,0FEH
 DB 002H,0FCH,001H,0F8H,002H,0F0H,001H,0E0H
 DB 002H,0C0H,001H,080H,001H,000H,001H,080H
 DB 06BH,000H,005H,038H,009H,000H,001H,018H
 DB 010H,000H,034H,0FFH,004H,000H,025H,0FFH
 DB 001H,0FEH,002H,0FCH,002H,0F8H,001H,0F0H
 DB 002H,0E0H,001H,0C0H,002H,080H,098H,000H
 DB 034H,0FFH,004H,000H,018H,0FFH,002H,0FEH
 DB 001H,0FCH,002H,0F8H,002H,0F0H,001H,0E0H
 DB 002H,0C0H,001H,080H,035H,000H,001H,0C0H
 DB 026H,000H,005H,00EH,044H,000H,034H,0FFH
 DB 004H,000H,00CH,0FFH,001H,0FEH,002H,0FCH
 DB 002H,0F8H,001H,0F0H,002H,0E0H,001H,0C0H
 DB 002H,080H,0B1H,000H,000H

; ------------------------------------------------------------
; Палитра картинок
; Picture palette
; ------------------------------------------------------------
PPAL:
 DB 000H,0FFH,040H,083H,037H,01FH,013H,007H
 DB 030H,018H,0F8H,0ADH,05BH,09FH,07FH,0D1H
SDONE:
 DB 02FH,01AH,019H,00CH,00FH,012H,036H,000H
 DB 02EH,01AH,019H,02CH,028H,00FH,012H,0FFH

; ------------------------------------------------------------
; Тексты ввода имени
; Name entry texts
; ------------------------------------------------------------
TXTN:
 DB 0EBH,090H,00CH,00CH,00FH,028H,02BH,000H
 DB 02BH,017H,039H,0FFH,0E2H,058H,00CH,00CH
 DB 00FH,01AH,022H,000H,00CH,012H,02BH,02AH
 DB 000H,025H,000H,00CH,035H,026H,019H,01AH
 DB 000H,026H,02FH,015H,00CH,035H,0FFH,0E8H
 DB 04AH,02EH,01AH,019H,026H,00FH,02DH,000H
 DB 025H,000H,028H,00BH,02DH,00FH,00FH,0FFH
 DB 000H
TXTH:
 DB 0EAH,0C8H,012H,00BH,016H,016H,000H,019H
 DB 010H,000H,010H,00BH,017H,00FH,0FFH,0EAH
 DB 008H,012H,00BH,029H,017H,02BH,000H,02EH
 DB 01AH,019H,026H,00FH,02DH,0FFH,000H

; ------------------------------------------------------------
; Делители таймера для нот (1.5 МГц / частота)
; Timer divisors for notes (1.5 MHz / frequency)
; ------------------------------------------------------------
NOTES:
 DB 000H,000H,0CBH,02CH,047H,02AH,0E8H,027H
 DB 0ABH,025H,08DH,023H,08FH,021H,0ACH,01FH
 DB 0E5H,01DH,038H,01CH,0A2H,01AH,024H,019H
 DB 0BAH,017H,066H,016H,024H,015H,0F4H,013H
 DB 0D5H,012H,0C7H,011H,0C7H,010H,0D6H,00FH
 DB 0F3H,00EH,01CH,00EH,051H,00DH,092H,00CH
 DB 0DDH,00BH,033H,00BH,092H,00AH,0FAH,009H
 DB 06BH,009H,0E3H,008H,064H,008H,0EBH,007H
 DB 079H,007H,00EH,007H,0A9H,006H,049H,006H
 DB 0EFH,005H,099H,005H,049H,005H,0FDH,004H
 DB 0B5H,004H,072H,004H,032H,004H,0F6H,003H
 DB 0BDH,003H,087H,003H,054H,003H,024H,003H
 DB 0F7H,002H

; ------------------------------------------------------------
; Мелодия: нота, длительность ... 255
; Melody: note, duration ... 255
; ------------------------------------------------------------
MUS1:
 DB 01DH,016H,020H,00BH,025H,00BH,024H,016H
 DB 020H,016H,022H,021H,01DH,00BH,019H,016H
 DB 01DH,016H,01EH,016H,022H,00BH,025H,00BH
 DB 022H,016H,01EH,016H,020H,021H,022H,00BH
 DB 020H,016H,01BH,016H,01DH,016H,020H,00BH
 DB 025H,00BH,027H,016H,025H,016H,024H,00BH
 DB 025H,00BH,022H,016H,01DH,02CH,01EH,016H
 DB 01DH,00BH,01BH,00BH,022H,016H,01EH,016H
 DB 020H,016H,024H,016H,027H,021H,000H,00BH
 DB 025H,021H,022H,00BH,01EH,016H,022H,016H
 DB 024H,021H,020H,00BH,01BH,016H,020H,016H
 DB 020H,016H,01DH,00BH,020H,00BH,024H,02CH
 DB 025H,016H,024H,00BH,022H,00BH,01DH,02CH
 DB 022H,016H,01EH,00BH,022H,00BH,025H,016H
 DB 027H,016H,027H,016H,024H,00BH,020H,00BH
 DB 01BH,016H,01EH,016H,01DH,016H,020H,016H
 DB 025H,02CH,025H,016H,020H,016H,01DH,016H
 DB 000H,016H,0FFH

; ------------------------------------------------------------
; Бас
; Bass
; ------------------------------------------------------------
MUS2:
 DB 001H,00BH,008H,00BH,00DH,00BH,008H,00BH
 DB 011H,00BH,008H,00BH,00DH,00BH,008H,00BH
 DB 00AH,00BH,011H,00BH,016H,00BH,011H,00BH
 DB 019H,00BH,011H,00BH,016H,00BH,011H,00BH
 DB 006H,00BH,00DH,00BH,012H,00BH,00DH,00BH
 DB 016H,00BH,00DH,00BH,012H,00BH,00DH,00BH
 DB 008H,00BH,00FH,00BH,014H,00BH,00FH,00BH
 DB 018H,00BH,00FH,00BH,014H,00BH,00FH,00BH
 DB 001H,00BH,008H,00BH,00DH,00BH,008H,00BH
 DB 011H,00BH,008H,00BH,00DH,00BH,008H,00BH
 DB 00AH,00BH,011H,00BH,016H,00BH,011H,00BH
 DB 019H,00BH,011H,00BH,016H,00BH,011H,00BH
 DB 003H,00BH,00AH,00BH,00FH,00BH,00AH,00BH
 DB 012H,00BH,00AH,00BH,00FH,00BH,00AH,00BH
 DB 008H,00BH,00FH,00BH,014H,00BH,00FH,00BH
 DB 018H,00BH,00FH,00BH,014H,00BH,00FH,00BH
 DB 006H,00BH,00DH,00BH,012H,00BH,00DH,00BH
 DB 016H,00BH,00DH,00BH,012H,00BH,00DH,00BH
 DB 008H,00BH,00FH,00BH,014H,00BH,00FH,00BH
 DB 018H,00BH,00FH,00BH,014H,00BH,00FH,00BH
 DB 005H,00BH,00CH,00BH,011H,00BH,00CH,00BH
 DB 014H,00BH,00CH,00BH,011H,00BH,00CH,00BH
 DB 00AH,00BH,011H,00BH,016H,00BH,011H,00BH
 DB 019H,00BH,011H,00BH,016H,00BH,011H,00BH
 DB 006H,00BH,00DH,00BH,012H,00BH,00DH,00BH
 DB 016H,00BH,00DH,00BH,012H,00BH,00DH,00BH
 DB 008H,00BH,00FH,00BH,014H,00BH,00FH,00BH
 DB 018H,00BH,00FH,00BH,014H,00BH,00FH,00BH
 DB 001H,00BH,008H,00BH,00DH,00BH,008H,00BH
 DB 011H,00BH,008H,00BH,00DH,00BH,008H,00BH
 DB 001H,00BH,008H,00BH,00DH,00BH,008H,00BH
 DB 011H,00BH,008H,00BH,00DH,00BH,008H,00BH
 DB 0FFH

; ------------------------------------------------------------
; Эффекты: делитель на каждый кадр ... 0
; Effects: one divisor per frame ... 0
; ------------------------------------------------------------
FXJUMP:
 DB 088H,013H,06BH,00FH,035H,00CH,0C4H,009H
 DB 0D0H,007H,04DH,006H,000H,000H
FXGEM:
 DB 071H,004H,071H,004H,071H,004H,0F7H,002H
 DB 0F7H,002H,0F7H,002H,0F7H,002H,0F7H,002H
 DB 0F7H,002H,000H,000H
FXSTOMP:
 DB 083H,006H,0C4H,009H,0A6H,00EH,089H,016H
 DB 078H,022H,044H,035H,000H,000H
FXDIE:
 DB 05FH,008H,0AEH,008H,004H,009H,060H,009H
 DB 0C4H,009H,031H,00AH,0A7H,00AH,029H,00BH
 DB 0B8H,00BH,056H,00CH,005H,00DH,0C9H,00DH
 DB 0A6H,00EH,0A0H,00FH,0BEH,010H,007H,012H
 DB 088H,013H,04FH,015H,070H,017H,00BH,01AH
 DB 04CH,01DH,07BH,021H,010H,027H,0E0H,02EH
 DB 000H,000H
FXWIN:
 DB 034H,00BH,034H,00BH,034H,00BH,034H,00BH
 DB 0E4H,008H,0E4H,008H,0E4H,008H,0E4H,008H
 DB 079H,007H,079H,007H,079H,007H,079H,007H
 DB 099H,005H,099H,005H,099H,005H,099H,005H
 DB 079H,007H,079H,007H,079H,007H,079H,007H
 DB 099H,005H,099H,005H,099H,005H,099H,005H
 DB 000H,000H
FXOVER:
 DB 0F3H,00EH,0F3H,00EH,0F3H,00EH,0F3H,00EH
 DB 0F3H,00EH,0F3H,00EH,0F3H,00EH,0F3H,00EH
 DB 0F3H,00EH,0C1H,011H,0C1H,011H,0C1H,011H
 DB 0C1H,011H,0C1H,011H,0C1H,011H,0C1H,011H
 DB 0C1H,011H,0C1H,011H,05DH,016H,05DH,016H
 DB 05DH,016H,05DH,016H,05DH,016H,05DH,016H
 DB 05DH,016H,05DH,016H,05DH,016H,0E5H,01DH
 DB 0E5H,01DH,0E5H,01DH,0E5H,01DH,0E5H,01DH
 DB 0E5H,01DH,0E5H,01DH,0E5H,01DH,0E5H,01DH
 DB 0BAH,02CH,0BAH,02CH,0BAH,02CH,0BAH,02CH
 DB 0BAH,02CH,0BAH,02CH,0BAH,02CH,0BAH,02CH
 DB 0BAH,02CH,0BAH,02CH,0BAH,02CH,0BAH,02CH
 DB 0BAH,02CH,0BAH,02CH,0BAH,02CH,0BAH,02CH
 DB 0BAH,02CH,0BAH,02CH,000H,000H

; ------------------------------------------------------------
; Рисунок ударных на 4 такта: 0 бочка,1 хэт,2 малый,3 том
; 4-bar drum pattern: 0 kick,1 hat,2 snare,3 tom
; ------------------------------------------------------------
DPATT:
 DB 000H,001H,002H,001H,000H,000H,002H,001H
 DB 000H,001H,002H,001H,000H,000H,002H,001H
 DB 000H,001H,002H,001H,000H,000H,002H,001H
 DB 000H,001H,002H,001H,003H,003H,002H,002H

; ------------------------------------------------------------
; Адреса инструментов
; Instrument addresses
; ------------------------------------------------------------
DTAB:
 DW D_K
 DW D_H
 DW D_S
 DW D_T
 DW D_R

; ------------------------------------------------------------
; Бочка, хэт, малый, том
; Kick, hat, snare, tom
; ------------------------------------------------------------
D_K:
 DB 010H,027H,098H,03AH,0B5H,053H,030H,075H
 DB 000H,000H
D_H:
 DB 08AH,000H,000H,000H
D_S:
 DB 028H,000H,014H,000H,000H,000H
D_T:
 DB 0A2H,01AH,08DH,020H,010H,027H,0E0H,02EH
 DB 0CEH,037H,000H,000H

; ------------------------------------------------------------
; Картинки за уровни 10-70 и подписи
; Pictures for levels 10-70 with captions
; ------------------------------------------------------------
SC0:
 DB 000H,048H,020H,094H,00CH,000H,048H,020H
 DB 018H,006H,007H,074H,004H,008H,004H,005H
 DB 07CH,008H,008H,004H,004H,084H,00AH,008H
 DB 004H,004H,08CH,00AH,008H,004H,004H,094H
 DB 00AH,008H,004H,003H,09CH,00CH,008H,004H
 DB 004H,0A4H,00AH,008H,004H,004H,0ACH,00AH
 DB 008H,004H,004H,0B4H,00AH,008H,004H,005H
 DB 0BCH,008H,008H,004H,007H,0C4H,004H,008H
 DB 004H,007H,08CH,004H,008H,00CH,007H,094H
 DB 004H,008H,00CH,007H,09CH,004H,008H,00CH
 DB 007H,0A4H,004H,008H,00CH,007H,0ACH,004H
 DB 008H,00CH,014H,06CH,004H,008H,005H,013H
 DB 074H,006H,008H,005H,012H,07CH,008H,008H
 DB 005H,012H,084H,008H,008H,005H,012H,08CH
 DB 008H,008H,005H,012H,094H,008H,008H,005H
 DB 013H,09CH,006H,008H,005H,014H,0A4H,004H
 DB 008H,005H,015H,080H,002H,008H,00CH,014H
 DB 088H,004H,008H,00CH,015H,090H,002H,008H
 DB 00CH,008H,0CCH,002H,00AH,004H,008H,06AH
 DB 002H,00AH,004H,003H,09CH,002H,00AH,004H
 DB 00DH,09CH,002H,00AH,004H,01AH,060H,002H
 DB 03CH,00BH,018H,09CH,006H,010H,007H,0FFH
 DB 0EBH,0E8H,017H,00BH,00DH,01EH,00FH,01AH
 DB 00DH,015H,00BH,039H,0FFH,0EAH,0DEH,02FH
 DB 01AH,019H,00CH,00FH,012H,036H,000H,002H
 DB 001H,0FFH,0EAH,008H,012H,00BH,029H,017H
 DB 02BH,000H,02EH,01AH,019H,026H,00FH,02DH
 DB 0FFH,000H
SC1:
 DB 000H,048H,020H,094H,00FH,003H,097H,001H
 DB 002H,001H,017H,0A1H,001H,002H,00AH,013H
 DB 0ACH,001H,002H,00AH,00DH,090H,001H,002H
 DB 00AH,00AH,0C3H,001H,002H,00AH,019H,0CDH
 DB 001H,002H,00EH,01CH,0CCH,001H,002H,00EH
 DB 002H,08FH,001H,002H,00EH,01DH,0B4H,001H
 DB 002H,00EH,01BH,0CFH,001H,002H,001H,00BH
 DB 0AAH,001H,002H,001H,001H,0A2H,001H,002H
 DB 00EH,003H,048H,00CH,038H,007H,004H,080H
 DB 002H,032H,007H,00AH,080H,002H,042H,007H
 DB 005H,0B2H,002H,008H,00BH,004H,0BAH,004H
 DB 008H,00BH,005H,0C2H,002H,008H,00BH,00BH
 DB 0C2H,002H,008H,00BH,00AH,0CAH,004H,008H
 DB 00BH,00BH,0D2H,002H,008H,00BH,011H,048H
 DB 00DH,050H,00CH,012H,058H,002H,010H,00EH
 DB 012H,078H,002H,010H,00EH,016H,058H,002H
 DB 010H,00EH,016H,078H,002H,010H,00EH,01AH
 DB 058H,002H,010H,00EH,01AH,078H,002H,010H
 DB 00EH,005H,058H,002H,014H,00EH,009H,058H
 DB 002H,014H,00EH,00CH,058H,002H,014H,00EH
 DB 000H,048H,020H,008H,006H,0FFH,0EDH,0E8H
 DB 02AH,00BH,00CH,019H,028H,0FFH,0EAH,0DEH
 DB 02FH,01AH,019H,00CH,00FH,012H,036H,000H
 DB 003H,001H,0FFH,0EAH,008H,012H,00BH,029H
 DB 017H,02BH,000H,02EH,01AH,019H,026H,00FH
 DB 02DH,0FFH,000H
SC2:
 DB 000H,048H,020H,094H,002H,00FH,0D1H,001H
 DB 002H,001H,017H,0C8H,001H,002H,00AH,004H
 DB 08DH,001H,002H,00EH,010H,0D2H,001H,002H
 DB 001H,00CH,0C8H,001H,002H,00AH,01EH,0BEH
 DB 001H,002H,00AH,009H,0A9H,001H,002H,00AH
 DB 009H,0CEH,001H,002H,00EH,000H,094H,001H
 DB 002H,001H,002H,0B2H,001H,002H,001H,011H
 DB 0C8H,001H,002H,00AH,018H,0C2H,001H,002H
 DB 00EH,01CH,09DH,001H,002H,00EH,006H,090H
 DB 001H,002H,001H,01FH,0A7H,001H,002H,00EH
 DB 01BH,0B2H,001H,002H,00EH,018H,0D5H,001H
 DB 002H,00EH,01AH,0D6H,001H,002H,001H,015H
 DB 08FH,001H,002H,00EH,00AH,0B5H,001H,002H
 DB 00AH,006H,0A7H,001H,002H,00AH,011H,0B0H
 DB 001H,002H,001H,004H,0C9H,001H,002H,00AH
 DB 01EH,097H,001H,002H,00EH,004H,0C0H,001H
 DB 002H,001H,001H,0B1H,001H,002H,00EH,01AH
 DB 09BH,001H,002H,001H,002H,0BCH,001H,002H
 DB 00AH,015H,0D2H,001H,002H,00EH,00FH,090H
 DB 001H,002H,00EH,000H,095H,001H,002H,001H
 DB 002H,0A5H,001H,002H,00EH,012H,0ADH,001H
 DB 002H,001H,002H,0B7H,001H,002H,00EH,017H
 DB 09DH,001H,002H,00EH,018H,0C6H,001H,002H
 DB 00AH,018H,0D3H,001H,002H,001H,011H,0C3H
 DB 001H,002H,00AH,00FH,0B2H,001H,002H,00EH
 DB 010H,0CEH,001H,002H,00EH,015H,08DH,001H
 DB 002H,00EH,014H,08EH,001H,002H,00EH,008H
 DB 093H,001H,002H,00AH,015H,0C7H,001H,002H
 DB 00EH,016H,0AFH,001H,002H,00AH,000H,048H
 DB 020H,010H,009H,00DH,06EH,006H,050H,00BH
 DB 010H,0D6H,001H,008H,007H,00FH,0CEH,003H
 DB 008H,007H,00EH,0C6H,005H,008H,007H,00DH
 DB 0BEH,007H,008H,007H,00FH,090H,002H,008H
 DB 00AH,00EH,098H,004H,008H,00AH,00EH,0A0H
 DB 004H,008H,00AH,00FH,0A8H,002H,008H,00AH
 DB 00BH,068H,002H,020H,007H,013H,068H,002H
 DB 020H,007H,00EH,060H,004H,00EH,005H,00FH
 DB 058H,002H,008H,00EH,003H,09CH,004H,008H
 DB 00EH,002H,0A4H,006H,008H,00EH,002H,0ACH
 DB 006H,008H,00EH,001H,0B4H,008H,008H,00EH
 DB 002H,0BCH,006H,008H,00EH,002H,0C4H,006H
 DB 008H,00EH,003H,0CCH,004H,008H,00EH,0FFH
 DB 0EAH,0E8H,00DH,01EH,00BH,01AH,01EH,000H
 DB 01AH,00BH,015H,00FH,01EH,035H,0FFH,0EAH
 DB 0DEH,02FH,01AH,019H,00CH,00FH,012H,036H
 DB 000H,004H,001H,0FFH,0EAH,008H,012H,00BH
 DB 029H,017H,02BH,000H,02EH,01AH,019H,026H
 DB 00FH,02DH,0FFH,000H
SC3:
 DB 000H,048H,020H,094H,002H,00FH,0B2H,001H
 DB 002H,001H,019H,0C9H,001H,002H,001H,005H
 DB 094H,001H,002H,001H,019H,0D2H,001H,002H
 DB 00EH,003H,0A8H,001H,002H,00AH,017H,0AFH
 DB 001H,002H,001H,006H,0ADH,001H,002H,001H
 DB 001H,0ADH,001H,002H,00EH,00CH,0A1H,001H
 DB 002H,00EH,012H,0BBH,001H,002H,001H,015H
 DB 0BDH,001H,002H,00AH,00FH,0A2H,001H,002H
 DB 001H,01EH,0AFH,001H,002H,001H,013H,08CH
 DB 001H,002H,00EH,013H,0CDH,001H,002H,001H
 DB 01AH,0C2H,001H,002H,00AH,012H,0C3H,001H
 DB 002H,00EH,00AH,0A9H,001H,002H,00EH,010H
 DB 091H,001H,002H,001H,002H,0C7H,001H,002H
 DB 00AH,011H,0CEH,001H,002H,00AH,01EH,0B7H
 DB 001H,002H,001H,00CH,094H,001H,002H,00EH
 DB 00CH,0C4H,001H,002H,00EH,00BH,0B9H,001H
 DB 002H,00EH,018H,0A0H,004H,008H,00EH,017H
 DB 0A8H,006H,008H,00EH,017H,0B0H,006H,008H
 DB 00EH,016H,0B8H,008H,008H,00EH,017H,0C0H
 DB 006H,008H,00EH,017H,0C8H,006H,008H,00EH
 DB 018H,0D0H,004H,008H,00EH,000H,048H,004H
 DB 046H,00CH,000H,054H,001H,008H,004H,002H
 DB 054H,001H,008H,00EH,000H,066H,001H,008H
 DB 004H,002H,066H,001H,008H,00CH,000H,078H
 DB 001H,008H,00EH,002H,078H,001H,008H,00EH
 DB 005H,048H,005H,06EH,00CH,005H,054H,001H
 DB 008H,004H,007H,054H,001H,008H,004H,009H
 DB 054H,001H,008H,004H,005H,066H,001H,008H
 DB 004H,007H,066H,001H,008H,00EH,009H,066H
 DB 001H,008H,00CH,005H,078H,001H,008H,00EH
 DB 007H,078H,001H,008H,004H,009H,078H,001H
 DB 008H,004H,005H,08AH,001H,008H,00CH,007H
 DB 08AH,001H,008H,00CH,009H,08AH,001H,008H
 DB 00EH,005H,09CH,001H,008H,00EH,007H,09CH
 DB 001H,008H,004H,009H,09CH,001H,008H,004H
 DB 005H,0AEH,001H,008H,00EH,007H,0AEH,001H
 DB 008H,004H,009H,0AEH,001H,008H,004H,00BH
 DB 048H,003H,03CH,00CH,00BH,054H,001H,008H
 DB 00CH,00DH,054H,001H,008H,00EH,00BH,066H
 DB 001H,008H,00EH,00DH,066H,001H,008H,004H
 DB 00BH,078H,001H,008H,004H,00DH,078H,001H
 DB 008H,00EH,00FH,048H,006H,07CH,00CH,00FH
 DB 054H,001H,008H,00EH,011H,054H,001H,008H
 DB 00CH,013H,054H,001H,008H,00CH,00FH,066H
 DB 001H,008H,00EH,011H,066H,001H,008H,004H
 DB 013H,066H,001H,008H,00CH,00FH,078H,001H
 DB 008H,00EH,011H,078H,001H,008H,00CH,013H
 DB 078H,001H,008H,00EH,00FH,08AH,001H,008H
 DB 00CH,011H,08AH,001H,008H,004H,013H,08AH
 DB 001H,008H,004H,00FH,09CH,001H,008H,004H
 DB 011H,09CH,001H,008H,00EH,013H,09CH,001H
 DB 008H,00EH,00FH,0AEH,001H,008H,004H,011H
 DB 0AEH,001H,008H,00CH,013H,0AEH,001H,008H
 DB 00EH,016H,048H,004H,050H,00CH,016H,054H
 DB 001H,008H,004H,018H,054H,001H,008H,00EH
 DB 016H,066H,001H,008H,00CH,018H,066H,001H
 DB 008H,00CH,016H,078H,001H,008H,00EH,018H
 DB 078H,001H,008H,00CH,016H,08AH,001H,008H
 DB 004H,018H,08AH,001H,008H,00EH,01BH,048H
 DB 005H,064H,00CH,01BH,054H,001H,008H,00EH
 DB 01DH,054H,001H,008H,00CH,01FH,054H,001H
 DB 008H,00EH,01BH,066H,001H,008H,00EH,01DH
 DB 066H,001H,008H,00EH,01FH,066H,001H,008H
 DB 004H,01BH,078H,001H,008H,004H,01DH,078H
 DB 001H,008H,00EH,01FH,078H,001H,008H,00EH
 DB 01BH,08AH,001H,008H,004H,01DH,08AH,001H
 DB 008H,004H,01FH,08AH,001H,008H,004H,01BH
 DB 09CH,001H,008H,00EH,01DH,09CH,001H,008H
 DB 00CH,01FH,09CH,001H,008H,00EH,0FFH,0EAH
 DB 0E8H,012H,019H,032H,012H,019H,02CH,000H
 DB 027H,019H,01AH,019H,028H,0FFH,0EAH,0DEH
 DB 02FH,01AH,019H,00CH,00FH,012H,036H,000H
 DB 005H,001H,0FFH,0EAH,008H,012H,00BH,029H
 DB 017H,02BH,000H,02EH,01AH,019H,026H,00FH
 DB 02DH,0FFH,000H
SC4:
 DB 000H,048H,020H,094H,00FH,000H,048H,020H
 DB 010H,004H,001H,058H,001H,038H,008H,002H
 DB 074H,001H,012H,009H,004H,058H,001H,020H
 DB 008H,005H,068H,001H,00AH,009H,01BH,058H
 DB 001H,040H,008H,01CH,078H,001H,015H,009H
 DB 01EH,058H,001H,028H,008H,01FH,06CH,001H
 DB 00DH,009H,008H,0AAH,005H,010H,005H,009H
 DB 0A2H,003H,020H,005H,00DH,0A2H,001H,020H
 DB 005H,009H,0AEH,001H,006H,001H,014H,078H
 DB 005H,010H,00DH,015H,070H,003H,020H,00DH
 DB 019H,070H,001H,020H,00DH,015H,07CH,001H
 DB 006H,001H,00EH,0C4H,005H,010H,004H,00FH
 DB 0BCH,003H,020H,004H,013H,0BCH,001H,020H
 DB 004H,00FH,0C8H,001H,006H,001H,011H,08EH
 DB 002H,008H,00AH,011H,096H,002H,008H,00AH
 DB 012H,0A2H,002H,008H,00AH,012H,0AAH,002H
 DB 008H,00AH,011H,0B4H,002H,008H,00AH,011H
 DB 0BCH,002H,008H,00AH,006H,084H,002H,008H
 DB 00AH,006H,08CH,002H,008H,00AH,0FFH,0E9H
 DB 0E8H,02EH,019H,028H,00CH,019H,028H,012H
 DB 035H,02CH,000H,017H,02BH,01AH,0FFH,0EAH
 DB 0DEH,02FH,01AH,019H,00CH,00FH,012H,036H
 DB 000H,006H,001H,0FFH,0EAH,008H,012H,00BH
 DB 029H,017H,02BH,000H,02EH,01AH,019H,026H
 DB 00FH,02DH,0FFH,000H
SC5:
 DB 000H,048H,020H,094H,00AH,017H,09CH,004H
 DB 008H,00EH,016H,0A4H,006H,008H,00EH,016H
 DB 0ACH,006H,008H,00EH,015H,0B4H,008H,008H
 DB 00EH,016H,0BCH,006H,008H,00EH,016H,0C4H
 DB 006H,008H,00EH,017H,0CCH,004H,008H,00EH
 DB 008H,088H,001H,008H,00CH,007H,080H,003H
 DB 008H,00CH,006H,078H,005H,008H,00CH,005H
 DB 070H,007H,008H,00CH,004H,068H,009H,008H
 DB 00CH,003H,060H,00BH,008H,00CH,002H,058H
 DB 00DH,008H,00CH,001H,050H,00FH,008H,00CH
 DB 000H,048H,011H,008H,00CH,008H,088H,001H
 DB 008H,001H,007H,080H,003H,008H,001H,006H
 DB 078H,005H,008H,001H,015H,0B0H,001H,008H
 DB 003H,014H,0A8H,003H,008H,003H,013H,0A0H
 DB 005H,008H,003H,012H,098H,007H,008H,003H
 DB 011H,090H,009H,008H,003H,010H,088H,00BH
 DB 008H,003H,00FH,080H,00DH,008H,003H,00EH
 DB 078H,00FH,008H,003H,00DH,070H,011H,008H
 DB 003H,00CH,068H,013H,008H,003H,00BH,060H
 DB 015H,008H,003H,00AH,058H,016H,008H,003H
 DB 009H,050H,017H,008H,003H,008H,048H,018H
 DB 008H,003H,015H,0B0H,001H,008H,001H,014H
 DB 0A8H,003H,008H,001H,013H,0A0H,005H,008H
 DB 001H,012H,098H,007H,008H,001H,000H,048H
 DB 020H,010H,008H,015H,0B8H,001H,01EH,006H
 DB 016H,0C8H,003H,00EH,007H,0FFH,0E9H,0E8H
 DB 027H,019H,01AH,012H,00BH,039H,000H,00CH
 DB 00FH,01AH,033H,02BH,012H,00BH,0FFH,0EAH
 DB 0DEH,02FH,01AH,019H,00CH,00FH,012H,036H
 DB 000H,007H,001H,0FFH,0EAH,008H,012H,00BH
 DB 029H,017H,02BH,000H,02EH,01AH,019H,026H
 DB 00FH,02DH,0FFH,000H
SC6:
 DB 000H,048H,020H,094H,000H,014H,09FH,001H
 DB 002H,00EH,003H,095H,001H,002H,00AH,006H
 DB 0BAH,001H,002H,00AH,003H,0CCH,001H,002H
 DB 001H,002H,097H,001H,002H,00EH,01AH,094H
 DB 001H,002H,001H,005H,0D2H,001H,002H,00EH
 DB 003H,0D4H,001H,002H,001H,00EH,0D6H,001H
 DB 002H,001H,019H,092H,001H,002H,001H,002H
 DB 0D3H,001H,002H,001H,012H,0C1H,001H,002H
 DB 001H,007H,0D5H,001H,002H,00EH,00BH,099H
 DB 001H,002H,00AH,00CH,0BBH,001H,002H,001H
 DB 004H,0D4H,001H,002H,001H,00DH,0CBH,001H
 DB 002H,00AH,01BH,0B4H,001H,002H,00EH,01DH
 DB 0BAH,001H,002H,00EH,00FH,0A3H,001H,002H
 DB 00AH,00FH,096H,001H,002H,00AH,013H,0CFH
 DB 001H,002H,00EH,015H,0C5H,001H,002H,00EH
 DB 004H,09BH,001H,002H,00AH,01AH,0A1H,001H
 DB 002H,00EH,009H,0CAH,001H,002H,00EH,002H
 DB 095H,001H,002H,00AH,014H,0B7H,001H,002H
 DB 00AH,016H,0CBH,001H,002H,00AH,01DH,094H
 DB 001H,002H,001H,011H,0C8H,001H,002H,00AH
 DB 004H,093H,001H,002H,00AH,013H,0D5H,001H
 DB 002H,00AH,01CH,0B0H,001H,002H,00AH,018H
 DB 0B8H,001H,002H,001H,01DH,0B9H,001H,002H
 DB 001H,007H,0CBH,001H,002H,001H,00DH,0B0H
 DB 001H,002H,001H,00FH,0BEH,001H,002H,00EH
 DB 01FH,096H,001H,002H,001H,01CH,0BFH,001H
 DB 002H,00AH,011H,09DH,001H,002H,00EH,011H
 DB 0C1H,001H,002H,00EH,018H,0A9H,001H,002H
 DB 001H,005H,0A2H,001H,002H,001H,00EH,0A9H
 DB 001H,002H,001H,01FH,0A3H,001H,002H,00EH
 DB 012H,08CH,001H,002H,001H,01AH,0D0H,001H
 DB 002H,00EH,014H,09CH,001H,002H,00AH,003H
 DB 0C6H,001H,002H,00AH,019H,0BEH,001H,002H
 DB 00EH,019H,099H,001H,002H,00EH,019H,093H
 DB 001H,002H,001H,004H,0A6H,001H,002H,00EH
 DB 00AH,09AH,001H,002H,00EH,003H,099H,001H
 DB 002H,001H,009H,0D0H,001H,002H,001H,017H
 DB 08FH,001H,002H,001H,00DH,0BCH,001H,002H
 DB 001H,005H,046H,004H,008H,008H,003H,04EH
 DB 008H,008H,008H,002H,056H,00AH,008H,008H
 DB 002H,05EH,00AH,008H,008H,001H,066H,00CH
 DB 008H,008H,001H,06EH,00CH,008H,008H,001H
 DB 076H,00CH,008H,008H,001H,07EH,00CH,008H
 DB 008H,002H,086H,00AH,008H,008H,002H,08EH
 DB 00AH,008H,008H,003H,096H,008H,008H,008H
 DB 005H,09EH,004H,008H,008H,004H,06AH,004H
 DB 008H,009H,004H,072H,004H,008H,009H,004H
 DB 07AH,004H,008H,009H,004H,082H,004H,008H
 DB 009H,004H,08AH,004H,008H,009H,00DH,0A0H
 DB 010H,010H,00BH,013H,088H,004H,008H,00CH
 DB 012H,090H,006H,008H,00CH,011H,098H,008H
 DB 008H,00CH,011H,0A0H,008H,008H,00CH,011H
 DB 0A8H,008H,008H,00CH,011H,0B0H,008H,008H
 DB 00CH,012H,0B8H,006H,008H,00CH,013H,0C0H
 DB 004H,008H,00CH,014H,09CH,002H,008H,00AH
 DB 013H,0A4H,004H,008H,00AH,014H,0ACH,002H
 DB 008H,00AH,00DH,088H,002H,040H,00FH,01BH
 DB 088H,002H,040H,00FH,0FFH,0E6H,0E8H,019H
 DB 01AH,026H,02BH,01EH,00BH,02DH,036H,012H
 DB 00BH,039H,000H,00DH,01EH,00BH,012H,031H
 DB 02BH,039H,0FFH,0EAH,0DEH,02FH,01AH,019H
 DB 00CH,00FH,012H,036H,000H,008H,001H,0FFH
 DB 0EAH,008H,012H,00BH,029H,017H,02BH,000H
 DB 02EH,01AH,019H,026H,00FH,02DH,0FFH,000H

; ------------------------------------------------------------
; Адреса картинок
; Picture addresses
; ------------------------------------------------------------
SCENES:
 DW SC0
 DW SC1
 DW SC2
 DW SC3
 DW SC4
 DW SC5
 DW SC6

; ------------------------------------------------------------
; Тексты поздравления
; Congratulation texts
; ------------------------------------------------------------
TXTP:
 DB 0EAH,0E0H,02EH,019H,02AH,028H,01AH,00BH
 DB 00CH,02DH,039H,00FH,017H,0FFH,0E5H,0D0H
 DB 00CH,00DH,00FH,000H,008H,003H,000H,02FH
 DB 01AH,019H,00CH,012H,039H,000H,02EH,01AH
 DB 019H,02CH,028H,00FH,012H,035H,0FFH,0E6H
 DB 0C0H,01EH,035H,000H,012H,00BH,00DH,01EH
 DB 019H,039H,034H,02BH,02CH,000H,017H,00BH
 DB 00DH,01EH,00FH,01AH,0FFH,0EAH,008H,012H
 DB 00BH,029H,017H,02BH,000H,02EH,01AH,019H
 DB 026H,00FH,02DH,0FFH,000H

; ------------------------------------------------------------
; Темы: TAn мелодия, TBn бас. 1-3 колючки, 4-6 метатель, 7-9 дрон, 10-16 картинки, 17 финал
; Themes: TAn melody, TBn bass. 1-3 spikers, 4-6 launcher, 7-9 drone, 10-16 pictures, 17 finale
; ------------------------------------------------------------
TA1:
 DB 020H,018H,022H,018H,01DH,030H,022H,018H
 DB 020H,018H,025H,030H,022H,030H,025H,018H
 DB 022H,018H,024H,018H,020H,018H,020H,030H
 DB 020H,018H,022H,018H,01DH,030H,022H,018H
 DB 020H,018H,01EH,018H,01DH,018H,020H,018H
 DB 01DH,018H,024H,018H,025H,018H,01DH,018H
 DB 01BH,018H,019H,030H,0FFH
TB1:
 DB 001H,00CH,008H,00CH,00DH,00CH,008H,00CH
 DB 001H,00CH,008H,00CH,00DH,00CH,008H,00CH
 DB 00AH,00CH,011H,00CH,016H,00CH,011H,00CH
 DB 00AH,00CH,011H,00CH,016H,00CH,011H,00CH
 DB 006H,00CH,00DH,00CH,012H,00CH,00DH,00CH
 DB 006H,00CH,00DH,00CH,012H,00CH,00DH,00CH
 DB 008H,00CH,00FH,00CH,014H,00CH,00FH,00CH
 DB 008H,00CH,00FH,00CH,014H,00CH,00FH,00CH
 DB 001H,00CH,008H,00CH,00DH,00CH,008H,00CH
 DB 001H,00CH,008H,00CH,00DH,00CH,008H,00CH
 DB 006H,00CH,00DH,00CH,012H,00CH,00DH,00CH
 DB 006H,00CH,00DH,00CH,012H,00CH,00DH,00CH
 DB 008H,00CH,00FH,00CH,014H,00CH,00FH,00CH
 DB 008H,00CH,00FH,00CH,014H,00CH,00FH,00CH
 DB 001H,00CH,008H,00CH,00DH,00CH,008H,00CH
 DB 001H,00CH,008H,00CH,00DH,00CH,008H,00CH
 DB 0FFH
TA2:
 DB 016H,018H,012H,018H,016H,00CH,014H,00CH
 DB 017H,018H,017H,00CH,01BH,00CH,01DH,018H
 DB 01BH,00CH,019H,00CH,01DH,018H,01EH,00CH
 DB 020H,00CH,022H,018H,019H,00CH,01DH,00CH
 DB 01BH,018H,01DH,018H,020H,018H,01DH,030H
 DB 022H,024H,022H,00CH,01BH,018H,01EH,018H
 DB 017H,00CH,01BH,00CH,01DH,018H,01BH,00CH
 DB 019H,00CH,01DH,018H,019H,00CH,01BH,00CH
 DB 017H,018H,014H,00CH,016H,00CH,017H,018H
 DB 016H,018H,014H,018H,012H,030H,0FFH
TB2:
 DB 006H,00CH,006H,00CH,00DH,00CH,006H,00CH
 DB 012H,00CH,006H,00CH,00DH,00CH,006H,00CH
 DB 00BH,00CH,00BH,00CH,012H,00CH,00BH,00CH
 DB 017H,00CH,00BH,00CH,012H,00CH,00BH,00CH
 DB 006H,00CH,006H,00CH,00DH,00CH,006H,00CH
 DB 012H,00CH,006H,00CH,00DH,00CH,006H,00CH
 DB 00DH,00CH,00DH,00CH,014H,00CH,00DH,00CH
 DB 019H,00CH,00DH,00CH,014H,00CH,00DH,00CH
 DB 00FH,00CH,00FH,00CH,016H,00CH,00FH,00CH
 DB 01BH,00CH,00FH,00CH,016H,00CH,00FH,00CH
 DB 00BH,00CH,00BH,00CH,012H,00CH,00BH,00CH
 DB 017H,00CH,00BH,00CH,012H,00CH,00BH,00CH
 DB 00DH,00CH,00DH,00CH,014H,00CH,00DH,00CH
 DB 019H,00CH,00DH,00CH,014H,00CH,00DH,00CH
 DB 006H,00CH,006H,00CH,00DH,00CH,006H,00CH
 DB 012H,00CH,006H,00CH,00DH,00CH,006H,00CH
 DB 0FFH
TA3:
 DB 018H,021H,019H,00BH,020H,016H,022H,016H
 DB 01FH,016H,020H,00BH,01FH,00BH,01FH,016H
 DB 020H,016H,024H,00BH,024H,00BH,022H,016H
 DB 024H,00BH,024H,00BH,024H,016H,01DH,016H
 DB 01FH,016H,020H,02CH,018H,021H,019H,00BH
 DB 020H,016H,022H,016H,01FH,016H,020H,00BH
 DB 01FH,00BH,01FH,016H,020H,016H,01DH,021H
 DB 020H,00BH,01DH,016H,019H,016H,018H,016H
 DB 016H,016H,014H,02CH,0FFH
TB3:
 DB 008H,00BH,00FH,00BH,00CH,00BH,00FH,00BH
 DB 008H,00BH,00FH,00BH,00CH,00BH,00FH,00BH
 DB 00FH,00BH,016H,00BH,013H,00BH,016H,00BH
 DB 00FH,00BH,016H,00BH,013H,00BH,016H,00BH
 DB 011H,00BH,018H,00BH,014H,00BH,018H,00BH
 DB 011H,00BH,018H,00BH,014H,00BH,018H,00BH
 DB 00DH,00BH,014H,00BH,011H,00BH,014H,00BH
 DB 00DH,00BH,014H,00BH,011H,00BH,014H,00BH
 DB 008H,00BH,00FH,00BH,00CH,00BH,00FH,00BH
 DB 008H,00BH,00FH,00BH,00CH,00BH,00FH,00BH
 DB 00FH,00BH,016H,00BH,013H,00BH,016H,00BH
 DB 00FH,00BH,016H,00BH,013H,00BH,016H,00BH
 DB 00DH,00BH,014H,00BH,011H,00BH,014H,00BH
 DB 00DH,00BH,014H,00BH,011H,00BH,014H,00BH
 DB 008H,00BH,00FH,00BH,00CH,00BH,00FH,00BH
 DB 008H,00BH,00FH,00BH,00CH,00BH,00FH,00BH
 DB 0FFH
TA4:
 DB 01DH,009H,019H,009H,01DH,012H,01DH,009H
 DB 019H,009H,018H,012H,019H,009H,016H,009H
 DB 019H,012H,016H,009H,015H,009H,016H,012H
 DB 012H,012H,016H,009H,018H,009H,025H,012H
 DB 022H,012H,01DH,012H,021H,012H,024H,024H
 DB 01DH,009H,019H,009H,01DH,012H,01DH,009H
 DB 019H,009H,018H,012H,022H,009H,01EH,009H
 DB 022H,012H,01EH,009H,01DH,009H,01EH,012H
 DB 024H,012H,025H,012H,021H,009H,022H,009H
 DB 024H,012H,019H,012H,018H,012H,016H,024H
 DB 0FFH
TB4:
 DB 00AH,009H,016H,009H,00AH,009H,016H,009H
 DB 00AH,009H,016H,009H,00AH,009H,016H,009H
 DB 00AH,009H,016H,009H,00AH,009H,016H,009H
 DB 00AH,009H,016H,009H,00AH,009H,016H,009H
 DB 012H,009H,01EH,009H,012H,009H,01EH,009H
 DB 012H,009H,01EH,009H,012H,009H,01EH,009H
 DB 011H,009H,01DH,009H,011H,009H,01DH,009H
 DB 011H,009H,01DH,009H,011H,009H,01DH,009H
 DB 00AH,009H,016H,009H,00AH,009H,016H,009H
 DB 00AH,009H,016H,009H,00AH,009H,016H,009H
 DB 00FH,009H,01BH,009H,00FH,009H,01BH,009H
 DB 00FH,009H,01BH,009H,00FH,009H,01BH,009H
 DB 011H,009H,01DH,009H,011H,009H,01DH,009H
 DB 011H,009H,01DH,009H,011H,009H,01DH,009H
 DB 00AH,009H,016H,009H,00AH,009H,016H,009H
 DB 00AH,009H,016H,009H,00AH,009H,016H,009H
 DB 0FFH
TA5:
 DB 01BH,009H,01AH,009H,01BH,012H,01BH,009H
 DB 01DH,009H,020H,012H,01EH,012H,01BH,012H
 DB 023H,009H,027H,009H,026H,012H,023H,01BH
 DB 027H,009H,027H,012H,023H,012H,026H,012H
 DB 029H,012H,026H,024H,01BH,009H,01AH,009H
 DB 01BH,012H,01BH,009H,01DH,009H,020H,012H
 DB 01EH,012H,01BH,012H,023H,009H,027H,009H
 DB 026H,012H,022H,01BH,026H,009H,029H,012H
 DB 027H,012H,01EH,012H,01DH,012H,01BH,024H
 DB 0FFH
TB5:
 DB 003H,009H,003H,009H,00FH,009H,003H,009H
 DB 00AH,009H,003H,009H,00FH,009H,003H,009H
 DB 00BH,009H,00BH,009H,017H,009H,00BH,009H
 DB 012H,009H,00BH,009H,017H,009H,00BH,009H
 DB 008H,009H,008H,009H,014H,009H,008H,009H
 DB 00FH,009H,008H,009H,014H,009H,008H,009H
 DB 00AH,009H,00AH,009H,016H,009H,00AH,009H
 DB 011H,009H,00AH,009H,016H,009H,00AH,009H
 DB 003H,009H,003H,009H,00FH,009H,003H,009H
 DB 00AH,009H,003H,009H,00FH,009H,003H,009H
 DB 00BH,009H,00BH,009H,017H,009H,00BH,009H
 DB 012H,009H,00BH,009H,017H,009H,00BH,009H
 DB 00AH,009H,00AH,009H,016H,009H,00AH,009H
 DB 011H,009H,00AH,009H,016H,009H,00AH,009H
 DB 003H,009H,003H,009H,00FH,009H,003H,009H
 DB 00AH,009H,003H,009H,00FH,009H,003H,009H
 DB 0FFH
TA6:
 DB 024H,01BH,028H,009H,029H,012H,028H,012H
 DB 029H,009H,025H,009H,022H,012H,01DH,009H
 DB 020H,009H,022H,012H,024H,009H,028H,009H
 DB 029H,012H,029H,009H,02CH,009H,029H,012H
 DB 02BH,012H,02CH,012H,024H,024H,020H,01BH
 DB 024H,009H,025H,012H,029H,012H,029H,009H
 DB 025H,009H,022H,012H,01DH,009H,020H,009H
 DB 022H,012H,02BH,012H,02CH,009H,02BH,009H
 DB 02BH,012H,028H,012H,020H,012H,01FH,012H
 DB 01DH,024H,0FFH
TB6:
 DB 005H,009H,00CH,009H,005H,009H,011H,009H
 DB 005H,009H,00CH,009H,005H,009H,008H,009H
 DB 00AH,009H,011H,009H,00AH,009H,016H,009H
 DB 00AH,009H,011H,009H,00AH,009H,00DH,009H
 DB 005H,009H,00CH,009H,005H,009H,011H,009H
 DB 005H,009H,00CH,009H,005H,009H,008H,009H
 DB 00CH,009H,013H,009H,00CH,009H,018H,009H
 DB 00CH,009H,013H,009H,00CH,009H,010H,009H
 DB 00DH,009H,014H,009H,00DH,009H,019H,009H
 DB 00DH,009H,014H,009H,00DH,009H,011H,009H
 DB 00AH,009H,011H,009H,00AH,009H,016H,009H
 DB 00AH,009H,011H,009H,00AH,009H,00DH,009H
 DB 00CH,009H,013H,009H,00CH,009H,018H,009H
 DB 00CH,009H,013H,009H,00CH,009H,010H,009H
 DB 005H,009H,00CH,009H,005H,009H,011H,009H
 DB 005H,009H,00CH,009H,005H,009H,008H,009H
 DB 0FFH
TA7:
 DB 019H,007H,01BH,007H,019H,007H,01CH,007H
 DB 025H,00EH,024H,007H,025H,007H,025H,007H
 DB 024H,007H,021H,00EH,021H,007H,024H,007H
 DB 027H,007H,028H,007H,028H,007H,027H,007H
 DB 028H,00EH,025H,007H,024H,007H,027H,007H
 DB 024H,007H,027H,00EH,028H,00EH,020H,01CH
 DB 019H,007H,01BH,007H,019H,007H,01CH,007H
 DB 025H,00EH,024H,007H,025H,007H,025H,00EH
 DB 027H,007H,025H,007H,025H,007H,027H,007H
 DB 025H,00EH,024H,007H,020H,007H,021H,00EH
 DB 024H,007H,020H,007H,01CH,007H,01BH,007H
 DB 01CH,00EH,01BH,00EH,019H,01CH,0FFH
TB7:
 DB 001H,007H,001H,007H,00DH,007H,001H,007H
 DB 001H,007H,001H,007H,00DH,007H,001H,007H
 DB 009H,007H,009H,007H,015H,007H,009H,007H
 DB 009H,007H,009H,007H,015H,007H,009H,007H
 DB 001H,007H,001H,007H,00DH,007H,001H,007H
 DB 001H,007H,001H,007H,00DH,007H,001H,007H
 DB 008H,007H,008H,007H,014H,007H,008H,007H
 DB 008H,007H,008H,007H,014H,007H,008H,007H
 DB 001H,007H,001H,007H,00DH,007H,001H,007H
 DB 001H,007H,001H,007H,00DH,007H,001H,007H
 DB 006H,007H,006H,007H,012H,007H,006H,007H
 DB 006H,007H,006H,007H,012H,007H,006H,007H
 DB 008H,007H,008H,007H,014H,007H,008H,007H
 DB 008H,007H,008H,007H,014H,007H,008H,007H
 DB 001H,007H,001H,007H,00DH,007H,001H,007H
 DB 001H,007H,001H,007H,00DH,007H,001H,007H
 DB 0FFH
TA8:
 DB 024H,007H,023H,007H,020H,007H,01FH,007H
 DB 01FH,00EH,020H,007H,024H,007H,020H,007H
 DB 023H,007H,024H,007H,026H,007H,026H,00EH
 DB 024H,007H,026H,007H,027H,007H,027H,007H
 DB 027H,007H,024H,007H,027H,007H,027H,007H
 DB 027H,00EH,026H,00EH,027H,00EH,023H,01CH
 DB 024H,007H,026H,007H,024H,007H,023H,007H
 DB 020H,007H,01DH,007H,01BH,00EH,020H,007H
 DB 023H,007H,024H,007H,026H,007H,026H,00EH
 DB 024H,007H,026H,007H,01FH,007H,020H,007H
 DB 023H,00EH,026H,007H,027H,007H,027H,007H
 DB 027H,007H,01BH,00EH,01AH,00EH,018H,01CH
 DB 0FFH
TB8:
 DB 00CH,007H,018H,007H,00CH,007H,018H,007H
 DB 00BH,007H,00CH,007H,00CH,007H,018H,007H
 DB 00EH,007H,01AH,007H,00EH,007H,01AH,007H
 DB 00DH,007H,00EH,007H,00EH,007H,01AH,007H
 DB 00CH,007H,018H,007H,00CH,007H,018H,007H
 DB 00BH,007H,00CH,007H,00CH,007H,018H,007H
 DB 013H,007H,01FH,007H,013H,007H,01FH,007H
 DB 012H,007H,013H,007H,013H,007H,01FH,007H
 DB 014H,007H,020H,007H,014H,007H,020H,007H
 DB 013H,007H,014H,007H,014H,007H,020H,007H
 DB 00EH,007H,01AH,007H,00EH,007H,01AH,007H
 DB 00DH,007H,00EH,007H,00EH,007H,01AH,007H
 DB 013H,007H,01FH,007H,013H,007H,01FH,007H
 DB 012H,007H,013H,007H,013H,007H,01FH,007H
 DB 00CH,007H,018H,007H,00CH,007H,018H,007H
 DB 00BH,007H,00CH,007H,00CH,007H,018H,007H
 DB 0FFH
TA9:
 DB 022H,006H,023H,006H,027H,00CH,02AH,006H
 DB 02AH,006H,029H,006H,02AH,006H,02AH,006H
 DB 027H,006H,029H,006H,02AH,006H,022H,006H
 DB 023H,006H,022H,00CH,023H,00CH,022H,006H
 DB 023H,006H,027H,006H,026H,006H,023H,00CH
 DB 020H,00CH,022H,00CH,020H,018H,01EH,006H
 DB 022H,006H,026H,00CH,02AH,006H,027H,006H
 DB 023H,006H,026H,006H,026H,006H,027H,006H
 DB 029H,006H,026H,006H,029H,00CH,02AH,006H
 DB 027H,006H,029H,00CH,026H,006H,023H,006H
 DB 01DH,006H,01EH,006H,022H,00CH,01EH,00CH
 DB 01DH,00CH,01BH,018H,0FFH
TB9:
 DB 003H,006H,003H,006H,002H,006H,003H,006H
 DB 003H,006H,003H,006H,00FH,006H,00AH,006H
 DB 003H,006H,003H,006H,002H,006H,003H,006H
 DB 003H,006H,003H,006H,00FH,006H,00AH,006H
 DB 008H,006H,008H,006H,007H,006H,008H,006H
 DB 008H,006H,008H,006H,014H,006H,00FH,006H
 DB 008H,006H,008H,006H,007H,006H,008H,006H
 DB 008H,006H,008H,006H,014H,006H,00FH,006H
 DB 00BH,006H,00BH,006H,00AH,006H,00BH,006H
 DB 00BH,006H,00BH,006H,017H,006H,012H,006H
 DB 00AH,006H,00AH,006H,009H,006H,00AH,006H
 DB 00AH,006H,00AH,006H,016H,006H,011H,006H
 DB 00AH,006H,00AH,006H,009H,006H,00AH,006H
 DB 00AH,006H,00AH,006H,016H,006H,011H,006H
 DB 003H,006H,003H,006H,002H,006H,003H,006H
 DB 003H,006H,003H,006H,00FH,006H,00AH,006H
 DB 0FFH
TA10:
 DB 01FH,014H,020H,014H,022H,00AH,024H,00AH
 DB 022H,014H,026H,014H,029H,014H,029H,00AH
 DB 02BH,00AH,02BH,014H,02BH,014H,029H,00AH
 DB 027H,00AH,027H,014H,02BH,014H,022H,014H
 DB 024H,014H,022H,028H,020H,014H,01DH,014H
 DB 024H,00AH,022H,00AH,020H,014H,01FH,014H
 DB 01DH,014H,01FH,00AH,022H,00AH,026H,014H
 DB 022H,014H,01FH,014H,022H,00AH,024H,00AH
 DB 026H,014H,01FH,014H,01DH,014H,01BH,028H
 DB 0FFH
TB10:
 DB 003H,00AH,00AH,00AH,00FH,00AH,00AH,00AH
 DB 00AH,00AH,003H,00AH,00FH,00AH,00AH,00AH
 DB 00AH,00AH,011H,00AH,016H,00AH,011H,00AH
 DB 011H,00AH,00AH,00AH,016H,00AH,011H,00AH
 DB 003H,00AH,00AH,00AH,00FH,00AH,00AH,00AH
 DB 00AH,00AH,003H,00AH,00FH,00AH,00AH,00AH
 DB 00AH,00AH,011H,00AH,016H,00AH,011H,00AH
 DB 011H,00AH,00AH,00AH,016H,00AH,011H,00AH
 DB 008H,00AH,00FH,00AH,014H,00AH,00FH,00AH
 DB 00FH,00AH,008H,00AH,014H,00AH,00FH,00AH
 DB 003H,00AH,00AH,00AH,00FH,00AH,00AH,00AH
 DB 00AH,00AH,003H,00AH,00FH,00AH,00AH,00AH
 DB 00AH,00AH,011H,00AH,016H,00AH,011H,00AH
 DB 011H,00AH,00AH,00AH,016H,00AH,011H,00AH
 DB 003H,00AH,00AH,00AH,00FH,00AH,00AH,00AH
 DB 00AH,00AH,003H,00AH,00FH,00AH,00AH,00AH
 DB 0FFH
TA11:
 DB 014H,014H,013H,014H,014H,014H,013H,014H
 DB 010H,028H,014H,014H,013H,014H,013H,028H
 DB 013H,014H,016H,014H,017H,014H,014H,014H
 DB 017H,028H,014H,014H,013H,014H,014H,014H
 DB 013H,014H,010H,028H,014H,014H,013H,014H
 DB 01BH,028H,01BH,014H,01CH,014H,017H,014H
 DB 016H,014H,014H,028H,0FFH
TB11:
 DB 008H,00AH,008H,00AH,008H,00AH,008H,00AH
 DB 00FH,00AH,00FH,00AH,00FH,00AH,00FH,00AH
 DB 00DH,00AH,00DH,00AH,00DH,00AH,00DH,00AH
 DB 014H,00AH,014H,00AH,014H,00AH,014H,00AH
 DB 00FH,00AH,00FH,00AH,00FH,00AH,00FH,00AH
 DB 016H,00AH,016H,00AH,016H,00AH,016H,00AH
 DB 008H,00AH,008H,00AH,008H,00AH,008H,00AH
 DB 00FH,00AH,00FH,00AH,00FH,00AH,00FH,00AH
 DB 008H,00AH,008H,00AH,008H,00AH,008H,00AH
 DB 00FH,00AH,00FH,00AH,00FH,00AH,00FH,00AH
 DB 00DH,00AH,00DH,00AH,00DH,00AH,00DH,00AH
 DB 014H,00AH,014H,00AH,014H,00AH,014H,00AH
 DB 00FH,00AH,00FH,00AH,00FH,00AH,00FH,00AH
 DB 016H,00AH,016H,00AH,016H,00AH,016H,00AH
 DB 008H,00AH,008H,00AH,008H,00AH,008H,00AH
 DB 00FH,00AH,00FH,00AH,00FH,00AH,00FH,00AH
 DB 0FFH
TA12:
 DB 021H,008H,01FH,008H,01CH,008H,01FH,008H
 DB 021H,010H,024H,008H,028H,008H,01DH,008H
 DB 01FH,008H,01DH,008H,01FH,008H,022H,008H
 DB 024H,008H,028H,010H,024H,008H,022H,008H
 DB 024H,010H,028H,008H,02BH,008H,029H,008H
 DB 028H,008H,02BH,010H,02DH,010H,024H,020H
 DB 021H,008H,01FH,008H,01CH,008H,01FH,008H
 DB 021H,010H,024H,008H,028H,008H,01DH,008H
 DB 01FH,008H,01DH,008H,01FH,008H,022H,008H
 DB 024H,008H,028H,010H,028H,010H,026H,008H
 DB 028H,008H,02BH,008H,028H,008H,02BH,010H
 DB 021H,010H,01FH,010H,01DH,020H,0FFH
TB12:
 DB 005H,008H,011H,008H,005H,008H,011H,008H
 DB 005H,008H,011H,008H,005H,008H,011H,008H
 DB 00AH,008H,016H,008H,00AH,008H,016H,008H
 DB 00AH,008H,016H,008H,00AH,008H,016H,008H
 DB 00CH,008H,018H,008H,00CH,008H,018H,008H
 DB 00CH,008H,018H,008H,00CH,008H,018H,008H
 DB 00CH,008H,018H,008H,00CH,008H,018H,008H
 DB 00CH,008H,018H,008H,00CH,008H,018H,008H
 DB 005H,008H,011H,008H,005H,008H,011H,008H
 DB 005H,008H,011H,008H,005H,008H,011H,008H
 DB 00AH,008H,016H,008H,00AH,008H,016H,008H
 DB 00AH,008H,016H,008H,00AH,008H,016H,008H
 DB 00CH,008H,018H,008H,00CH,008H,018H,008H
 DB 00CH,008H,018H,008H,00CH,008H,018H,008H
 DB 005H,008H,011H,008H,005H,008H,011H,008H
 DB 005H,008H,011H,008H,005H,008H,011H,008H
 DB 0FFH
TA13:
 DB 012H,01AH,011H,01AH,012H,034H,015H,027H
 DB 017H,00DH,012H,034H,00EH,01AH,011H,01AH
 DB 00EH,01AH,011H,01AH,011H,01AH,00EH,01AH
 DB 014H,034H,012H,01AH,011H,01AH,012H,034H
 DB 015H,027H,017H,00DH,012H,034H,014H,027H
 DB 015H,00DH,014H,034H,015H,01AH,014H,01AH
 DB 012H,034H,0FFH
TB13:
 DB 006H,00DH,009H,00DH,00DH,00DH,009H,00DH
 DB 00DH,00DH,012H,00DH,00DH,00DH,009H,00DH
 DB 00EH,00DH,012H,00DH,015H,00DH,012H,00DH
 DB 015H,00DH,01AH,00DH,015H,00DH,012H,00DH
 DB 00BH,00DH,00EH,00DH,012H,00DH,00EH,00DH
 DB 012H,00DH,017H,00DH,012H,00DH,00EH,00DH
 DB 00DH,00DH,011H,00DH,014H,00DH,011H,00DH
 DB 014H,00DH,019H,00DH,014H,00DH,011H,00DH
 DB 006H,00DH,009H,00DH,00DH,00DH,009H,00DH
 DB 00DH,00DH,012H,00DH,00DH,00DH,009H,00DH
 DB 00EH,00DH,012H,00DH,015H,00DH,012H,00DH
 DB 015H,00DH,01AH,00DH,015H,00DH,012H,00DH
 DB 00DH,00DH,011H,00DH,014H,00DH,011H,00DH
 DB 014H,00DH,019H,00DH,014H,00DH,011H,00DH
 DB 006H,00DH,009H,00DH,00DH,00DH,009H,00DH
 DB 00DH,00DH,012H,00DH,00DH,00DH,009H,00DH
 DB 0FFH
TA14:
 DB 01DH,02AH,01BH,00EH,016H,038H,01BH,02AH
 DB 01DH,00EH,01BH,038H,01FH,01CH,021H,01CH
 DB 022H,01CH,01FH,01CH,024H,01CH,026H,01CH
 DB 021H,038H,01DH,02AH,01BH,00EH,016H,038H
 DB 01BH,02AH,01DH,00EH,01BH,038H,024H,01CH
 DB 021H,01CH,021H,038H,01AH,01CH,018H,01CH
 DB 016H,038H,0FFH
TB14:
 DB 00AH,00EH,011H,00EH,016H,00EH,011H,00EH
 DB 00EH,00EH,011H,00EH,016H,00EH,011H,00EH
 DB 00FH,00EH,016H,00EH,01BH,00EH,016H,00EH
 DB 013H,00EH,016H,00EH,01BH,00EH,016H,00EH
 DB 013H,00EH,01AH,00EH,01FH,00EH,01AH,00EH
 DB 016H,00EH,01AH,00EH,01FH,00EH,01AH,00EH
 DB 011H,00EH,018H,00EH,01DH,00EH,018H,00EH
 DB 015H,00EH,018H,00EH,01DH,00EH,018H,00EH
 DB 00AH,00EH,011H,00EH,016H,00EH,011H,00EH
 DB 00EH,00EH,011H,00EH,016H,00EH,011H,00EH
 DB 00FH,00EH,016H,00EH,01BH,00EH,016H,00EH
 DB 013H,00EH,016H,00EH,01BH,00EH,016H,00EH
 DB 011H,00EH,018H,00EH,01DH,00EH,018H,00EH
 DB 015H,00EH,018H,00EH,01DH,00EH,018H,00EH
 DB 00AH,00EH,011H,00EH,016H,00EH,011H,00EH
 DB 00EH,00EH,011H,00EH,016H,00EH,011H,00EH
 DB 0FFH
TA15:
 DB 018H,014H,01CH,00AH,01DH,00AH,01FH,014H
 DB 01DH,014H,01AH,014H,017H,00AH,015H,00AH
 DB 01AH,014H,01DH,014H,024H,014H,026H,00AH
 DB 028H,00AH,024H,014H,021H,014H,024H,014H
 DB 028H,014H,024H,028H,021H,00AH,01FH,00AH
 DB 01CH,014H,018H,00AH,01AH,00AH,01CH,014H
 DB 01DH,014H,01FH,014H,021H,00AH,023H,00AH
 DB 024H,014H,026H,014H,028H,014H,023H,00AH
 DB 021H,00AH,01FH,014H,01CH,014H,01AH,014H
 DB 018H,028H,0FFH
TB15:
 DB 00CH,00AH,010H,00AH,013H,00AH,018H,00AH
 DB 00CH,00AH,010H,00AH,013H,00AH,018H,00AH
 DB 013H,00AH,017H,00AH,01AH,00AH,01FH,00AH
 DB 013H,00AH,017H,00AH,01AH,00AH,01FH,00AH
 DB 011H,00AH,015H,00AH,018H,00AH,01DH,00AH
 DB 011H,00AH,015H,00AH,018H,00AH,01DH,00AH
 DB 00CH,00AH,010H,00AH,013H,00AH,018H,00AH
 DB 00CH,00AH,010H,00AH,013H,00AH,018H,00AH
 DB 015H,00AH,018H,00AH,01CH,00AH,021H,00AH
 DB 015H,00AH,018H,00AH,01CH,00AH,021H,00AH
 DB 011H,00AH,015H,00AH,018H,00AH,01DH,00AH
 DB 011H,00AH,015H,00AH,018H,00AH,01DH,00AH
 DB 013H,00AH,017H,00AH,01AH,00AH,01FH,00AH
 DB 013H,00AH,017H,00AH,01AH,00AH,01FH,00AH
 DB 00CH,00AH,010H,00AH,013H,00AH,018H,00AH
 DB 00CH,00AH,010H,00AH,013H,00AH,018H,00AH
 DB 0FFH
TA16:
 DB 019H,024H,01BH,00CH,01DH,030H,025H,018H
 DB 024H,018H,022H,018H,025H,018H,025H,024H
 DB 025H,00CH,01DH,030H,021H,018H,01DH,018H
 DB 018H,030H,019H,024H,01BH,00CH,01DH,030H
 DB 025H,018H,024H,018H,022H,018H,025H,018H
 DB 015H,024H,016H,00CH,015H,030H,019H,018H
 DB 018H,018H,016H,030H,0FFH
TB16:
 DB 00AH,00CH,011H,00CH,00AH,00CH,011H,00CH
 DB 016H,00CH,00AH,00CH,011H,00CH,00AH,00CH
 DB 012H,00CH,019H,00CH,012H,00CH,019H,00CH
 DB 01EH,00CH,012H,00CH,019H,00CH,012H,00CH
 DB 00DH,00CH,015H,00CH,00DH,00CH,015H,00CH
 DB 019H,00CH,00DH,00CH,015H,00CH,00DH,00CH
 DB 015H,00CH,01BH,00CH,015H,00CH,01BH,00CH
 DB 021H,00CH,015H,00CH,01BH,00CH,015H,00CH
 DB 00AH,00CH,011H,00CH,00AH,00CH,011H,00CH
 DB 016H,00CH,00AH,00CH,011H,00CH,00AH,00CH
 DB 012H,00CH,019H,00CH,012H,00CH,019H,00CH
 DB 01EH,00CH,012H,00CH,019H,00CH,012H,00CH
 DB 011H,00CH,018H,00CH,011H,00CH,018H,00CH
 DB 01DH,00CH,011H,00CH,018H,00CH,011H,00CH
 DB 00AH,00CH,011H,00CH,00AH,00CH,011H,00CH
 DB 016H,00CH,00AH,00CH,011H,00CH,00AH,00CH
 DB 0FFH
TA17:
 DB 020H,007H,022H,007H,024H,00EH,029H,007H
 DB 027H,007H,025H,007H,022H,007H,01EH,007H
 DB 020H,007H,01EH,00EH,01EH,007H,020H,007H
 DB 022H,007H,025H,007H,027H,007H,029H,007H
 DB 029H,00EH,024H,007H,020H,007H,024H,007H
 DB 027H,007H,029H,00EH,029H,00EH,029H,01CH
 DB 025H,007H,022H,007H,01EH,007H,020H,007H
 DB 019H,00EH,01DH,007H,01EH,007H,01BH,007H
 DB 019H,007H,018H,007H,016H,007H,01BH,00EH
 DB 01DH,007H,01EH,007H,020H,007H,022H,007H
 DB 024H,007H,020H,007H,020H,00EH,022H,007H
 DB 020H,007H,01DH,00EH,01BH,00EH,019H,01CH
 DB 0FFH
TB17:
 DB 001H,007H,00DH,007H,008H,007H,00DH,007H
 DB 005H,007H,00DH,007H,008H,007H,00DH,007H
 DB 006H,007H,012H,007H,00DH,007H,012H,007H
 DB 00AH,007H,012H,007H,00DH,007H,012H,007H
 DB 008H,007H,014H,007H,00FH,007H,014H,007H
 DB 00CH,007H,014H,007H,00FH,007H,014H,007H
 DB 001H,007H,00DH,007H,008H,007H,00DH,007H
 DB 005H,007H,00DH,007H,008H,007H,00DH,007H
 DB 006H,007H,012H,007H,00DH,007H,012H,007H
 DB 00AH,007H,012H,007H,00DH,007H,012H,007H
 DB 008H,007H,014H,007H,00FH,007H,014H,007H
 DB 00CH,007H,014H,007H,00FH,007H,014H,007H
 DB 008H,007H,014H,007H,00FH,007H,014H,007H
 DB 00CH,007H,014H,007H,00FH,007H,014H,007H
 DB 001H,007H,00DH,007H,008H,007H,00DH,007H
 DB 005H,007H,00DH,007H,008H,007H,00DH,007H
 DB 0FFH
DR_soft:
 DB 000H,004H,001H,004H,002H,004H,001H,004H
 DB 000H,004H,001H,004H,002H,004H,001H,004H
 DB 000H,004H,001H,004H,002H,004H,001H,004H
 DB 000H,004H,001H,004H,002H,004H,001H,001H
DR_walk:
 DB 000H,001H,002H,001H,000H,001H,002H,001H
 DB 000H,001H,002H,001H,000H,001H,002H,001H
 DB 000H,001H,002H,001H,000H,001H,002H,001H
 DB 000H,001H,002H,001H,003H,003H,001H,001H
DR_tense:
 DB 000H,001H,002H,001H,000H,000H,002H,001H
 DB 000H,001H,002H,001H,000H,000H,002H,001H
 DB 000H,001H,002H,001H,000H,000H,002H,001H
 DB 000H,000H,002H,001H,003H,003H,002H,002H
DR_rush:
 DB 000H,001H,002H,000H,001H,000H,002H,001H
 DB 000H,001H,002H,000H,001H,000H,002H,001H
 DB 000H,001H,002H,000H,001H,000H,002H,001H
 DB 000H,002H,000H,002H,003H,003H,003H,003H
DR_wild:
 DB 000H,000H,002H,001H,000H,000H,002H,002H
 DB 000H,000H,002H,001H,000H,000H,002H,002H
 DB 000H,000H,002H,001H,000H,000H,002H,002H
 DB 002H,002H,003H,003H,003H,003H,003H,000H
DR_party:
 DB 000H,001H,002H,000H,000H,000H,002H,000H
 DB 000H,001H,002H,000H,000H,000H,002H,000H
 DB 000H,001H,002H,000H,000H,000H,002H,000H
 DB 000H,002H,000H,002H,003H,003H,002H,002H
DR_wave:
 DB 000H,004H,001H,001H,004H,004H,002H,004H
 DB 000H,004H,001H,001H,004H,004H,002H,004H
 DB 000H,004H,001H,001H,004H,004H,002H,004H
 DB 000H,004H,001H,001H,003H,003H,002H,004H
D_R:
 DB 000H,000H

; ------------------------------------------------------------
; Таблица тем по 8 байт: мелодия, бас, ударные, темп
; Theme table, 8 bytes each: melody, bass, drums, tempo
; ------------------------------------------------------------
TRACKS:
 DW MUS1
 DW MUS2
 DW DPATT
 DB 11,0
 DW TA1
 DW TB1
 DW DR_soft
 DB 12,0
 DW TA2
 DW TB2
 DW DR_walk
 DB 12,0
 DW TA3
 DW TB3
 DW DR_walk
 DB 11,0
 DW TA4
 DW TB4
 DW DR_tense
 DB 9,0
 DW TA5
 DW TB5
 DW DR_tense
 DB 9,0
 DW TA6
 DW TB6
 DW DR_tense
 DB 9,0
 DW TA7
 DW TB7
 DW DR_rush
 DB 7,0
 DW TA8
 DW TB8
 DW DR_wild
 DB 7,0
 DW TA9
 DW TB9
 DW DR_wild
 DB 6,0
 DW TA10
 DW TB10
 DW DR_walk
 DB 10,0
 DW TA11
 DW TB11
 DW DR_tense
 DB 10,0
 DW TA12
 DW TB12
 DW DR_rush
 DB 8,0
 DW TA13
 DW TB13
 DW DR_soft
 DB 13,0
 DW TA14
 DW TB14
 DW DR_wave
 DB 14,0
 DW TA15
 DW TB15
 DW DR_walk
 DB 10,0
 DW TA16
 DW TB16
 DW DR_wave
 DB 12,0
 DW TA17
 DW TB17
 DW DR_party
 DB 7,0
AN0a:
 DB 008H,0CDH,002H,008H,004H,008H,06BH,002H
 DB 008H,004H,003H,09CH,001H,008H,004H,00EH
 DB 09CH,001H,008H,004H,004H,0BCH,001H,008H
 DB 00CH,00DH,0BCH,001H,008H,00CH,004H,07CH
 DB 001H,008H,00CH,00DH,07CH,001H,008H,00CH
 DB 0FFH
AN0b:
 DB 008H,0CDH,002H,008H,00CH,008H,06BH,002H
 DB 008H,00CH,003H,09CH,001H,008H,00CH,00EH
 DB 09CH,001H,008H,00CH,004H,0BCH,001H,008H
 DB 004H,00DH,0BCH,001H,008H,004H,004H,07CH
 DB 001H,008H,004H,00DH,07CH,001H,008H,004H
 DB 0FFH
AN1a:
 DB 003H,0BEH,003H,018H,00FH,003H,0C0H,002H
 DB 008H,00BH,009H,0C4H,002H,014H,00FH,009H
 DB 0D0H,002H,008H,00BH,012H,078H,002H,010H
 DB 005H,016H,078H,002H,010H,00EH,01AH,078H
 DB 002H,010H,005H,0FFH
AN1b:
 DB 003H,0BEH,003H,018H,00FH,003H,0CCH,003H
 DB 008H,00BH,009H,0C4H,002H,014H,00FH,009H
 DB 0C6H,002H,008H,00BH,012H,078H,002H,010H
 DB 00EH,016H,078H,002H,010H,005H,01AH,078H
 DB 002H,010H,00EH,0FFH
AN2a:
 DB 00EH,058H,004H,016H,002H,00EH,060H,004H
 DB 00EH,005H,00FH,058H,002H,008H,00EH,0FFH
AN2b:
 DB 00EH,058H,004H,016H,00EH,00FH,05EH,002H
 DB 010H,005H,0FFH
AN3a:
 DB 000H,054H,001H,008H,004H,007H,078H,001H
 DB 008H,00CH,00BH,066H,001H,008H,004H,011H
 DB 09CH,001H,008H,00CH,017H,078H,001H,008H
 DB 004H,01DH,08AH,001H,008H,00CH,00FH,078H
 DB 001H,008H,004H,005H,054H,001H,008H,00CH
 DB 0FFH
AN3b:
 DB 000H,054H,001H,008H,00CH,007H,078H,001H
 DB 008H,004H,00BH,066H,001H,008H,00CH,011H
 DB 09CH,001H,008H,004H,017H,078H,001H,008H
 DB 00CH,01DH,08AH,001H,008H,004H,00FH,078H
 DB 001H,008H,00CH,005H,054H,001H,008H,004H
 DB 0FFH
AN4a:
 DB 017H,060H,003H,070H,00FH,017H,064H,002H
 DB 008H,00AH,018H,088H,002H,008H,00AH,017H
 DB 0ACH,002H,008H,00AH,00CH,060H,002H,010H
 DB 00FH,00CH,068H,001H,010H,005H,0FFH
AN4b:
 DB 017H,060H,003H,070H,00FH,018H,074H,002H
 DB 008H,00AH,017H,098H,002H,008H,00AH,018H
 DB 0BCH,002H,008H,00AH,00CH,068H,002H,010H
 DB 00FH,00CH,060H,001H,010H,005H,0FFH
AN5a:
 DB 002H,0B0H,00CH,020H,00AH,003H,0B8H,001H
 DB 008H,000H,004H,0BCH,001H,008H,000H,005H
 DB 0B8H,001H,008H,000H,009H,0C4H,001H,008H
 DB 000H,00AH,0C8H,001H,008H,000H,00BH,0C4H
 DB 001H,008H,000H,0FFH
AN5b:
 DB 002H,0B0H,00CH,020H,00AH,003H,0C0H,001H
 DB 008H,000H,004H,0BCH,001H,008H,000H,005H
 DB 0C0H,001H,008H,000H,009H,0CCH,001H,008H
 DB 000H,00AH,0C8H,001H,008H,000H,00BH,0CCH
 DB 001H,008H,000H,0FFH
AN6a:
 DB 00DH,0A4H,001H,008H,007H,01CH,0A4H,001H
 DB 008H,004H,015H,0A4H,002H,008H,00AH,003H
 DB 0C4H,001H,004H,001H,00BH,0C4H,001H,004H
 DB 000H,01DH,064H,001H,004H,00EH,01DH,06CH
 DB 001H,004H,000H,0FFH
AN6b:
 DB 00DH,0A4H,001H,008H,004H,01CH,0A4H,001H
 DB 008H,007H,015H,0A4H,002H,008H,001H,00BH
 DB 0C4H,001H,004H,001H,003H,0C4H,001H,004H
 DB 000H,01DH,06CH,001H,004H,00EH,01DH,064H
 DB 001H,004H,000H,0FFH

; ------------------------------------------------------------
; Адреса кадров: два на картинку
; Frame addresses: two per picture
; ------------------------------------------------------------
ANIMS:
 DW AN0a
 DW AN0b
 DW AN1a
 DW AN1b
 DW AN2a
 DW AN2b
 DW AN3a
 DW AN3b
 DW AN4a
 DW AN4b
 DW AN5a
 DW AN5b
 DW AN6a
 DW AN6b

; ------------------------------------------------------------
; Мячики заставки: x,y,dx,dy
; Title balls: x,y,dx,dy
; ------------------------------------------------------------
TBST:
 DB 010H,078H,002H,002H,0DEH,064H,0FEH,002H
 DB 028H,0E8H,002H,0FEH

; ------------------------------------------------------------
; Таблица рекордов: 3 буквы, счет BCD (2 байта)
; High scores: 3 letters, BCD score (2 bytes)
; ------------------------------------------------------------
TABLE:
 DB 00CH,019H,00CH,000H,001H,01CH,00FH,022H
 DB 060H,000H,024H,00FH,00EH,040H,000H,017H
 DB 00BH,022H,020H,000H,00BH,00BH,00BH,010H
 DB 000H

; ------------------------------------------------------------
; ПЕРЕМЕННЫЕ
; VARIABLES
; ------------------------------------------------------------
; номер уровня 0-71 / level 0-71
LEVEL:
 DB 000H
; жизни / lives
LIVES:
 DB 000H
; осталось предметов / items left
LEFT:
 DB 000H
; адрес карты / map address
MAP:
 DB 000H,000H
; X Болтика / Boltik X
PX:
 DB 000H
; Y Болтика (снизу) / Boltik Y (from bottom)
PY:
 DB 000H
; старая позиция / old position
OP:
 DB 000H,000H
; голос 1: указатель, счетчик / voice 1: pointer, counter
V1:
 DB 000H,000H,000H
; голос 2 / voice 2
V2:
 DB 000H,000H,000H
; текущий эффект / current effect
SFXP:
 DB 000H,000H
; счет в сотнях, BCD / score in hundreds, BCD
SCORE:
 DB 000H,000H
; номер уровня BCD / level number, BCD
LVBCD:
 DB 000H
; поза / pose
POSE:
 DB 000H
; направление (0 вправо, 8 влево) / facing (0 right, 8 left)
FACE:
 DB 000H
; прошлые клавиши / previous keys
PREV:
 DB 000H
; имя игрока / player name
NAME:
 DB 000H,000H,000H
; вертикальная скорость / vertical speed
VY:
 DB 000H
; счетчик кадров / frame counter
TICK:
 DB 000H
; стрелки и ВК / arrows and Enter
KEYS:
 DB 000H
; пробел / space bar
SPACE:
 DB 000H
; предметы: x,y / items: x,y
GEMS:
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H
; 6 врагов по 5 байт / 6 enemies, 5 bytes each
FOES:
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H
; старые позиции врагов / old enemy positions
OE:
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H
; старые позиции снарядов / old shot positions
OS:
 DB 000H,000H,000H,000H,000H,000H
; 3 снаряда по 5 байт / 3 shots, 5 bytes each
SHOTS:
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H,000H,000H,000H
; рабочая копия снаряда / working copy of a shot
SH:
 DB 000H,000H,000H,000H,000H
; страница меню / menu page
PAGE:
 DB 000H
; таймер страницы / page timer
PTIM:
 DB 000H
; шаг танца / dance step
DSTEP:
 DB 000H
; плоскость для CLEAN / plane for CLEAN
PLANE:
 DB 000H
; новая колонка / new column
NCOL:
 DB 000H
; число строк / row count
CNT:
 DB 000H
; первая строка / first row
CST:
 DB 000H
; dx снаряда / shot dx
SDX:
 DB 000H
; мячики заставки / title balls
TBP:
 DB 000H,000H,000H,000H,000H,000H,000H,000H
 DB 000H,000H,000H,000H
; их старые позиции / their old positions
TBO:
 DB 000H,000H,000H,000H,000H,000H
; X мячика / ball X
BX:
 DB 000H
; Y мячика / ball Y
BY:
 DB 000H
; скорость X / X speed
BDX:
 DB 000H
; скорость Y / Y speed
BDY:
 DB 000H
; делитель таймера страницы / page timer divider
PDIV:
 DB 000H
; номер темы / theme number
TRACK:
 DB 000H
; кадров на восьмую / frames per eighth
TEMPO:
 DB 000H
; рисунок ударных / drum pattern
DPAT:
 DB 000H,000H
; номер картинки / picture index
AIDX:
 DB 000H
; кадр анимации / animation frame
AFR:
 DB 000H
; можно выходить / exit allowed
ARDY:
 DB 000H
; цвет рамки / border colour
BORDER:
 DB 000H
; прямоугольник: колонка / rectangle column
RC:
 DB 000H
; прямоугольник: y / rectangle y
RY:
 DB 000H
; ширина / width
RW:
 DB 000H
; высота / height
RH:
 DB 000H
; цвет / colour
RK:
 DB 000H
; плоскость / plane
RP_B:
 DB 000H
; кадры до удара / frames to next hit
DRT:
 DB 000H
; позиция в ритме / rhythm position
DRPOS:
 DB 000H
; текущий удар / current hit
DRSEQ:
 DB 000H,000H
; зерно шума / noise seed
NSEED:
 DB 000H
; типы врагов: 0 колючка,1 метатель,2 дрон / enemy types: 0 spiker,1 launcher,2 drone
ETYPE:
 DB 000H,000H,000H,000H,000H,000H
; таймеры стрельбы / shot timers
ETIM:
 DB 000H,000H,000H,000H,000H,000H
; тип рисуемого врага / type being drawn
ETV:
 DB 000H
; виды предметов / item kinds
KIND:
 DB 000H,000H,000H,000H,000H
; номер предмета / item index
GI:
 DB 000H
; ящик X / crate X
CX:
 DB 000H
; ящик Y (0 нет) / crate Y (0 none)
CY:
 DB 000H
; таймер ящика / crate timer
CTIM:
 DB 000H
; ящиков осталось / crates left
CLEFT:
 DB 000H
; зерно случайных чисел / random seed
SEED:
 DB 000H
