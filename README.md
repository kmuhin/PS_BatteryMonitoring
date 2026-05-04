# Мониторинг параметров работы аккумулятора ноутбука


## Статистика и параметры аккумулятора в реальном времени
`ps_BatteryMonitor.ps1` - скрипт  
`ps_BatteryMonitor.cmd` - запуск скрипта

Сохраняет важные события и статистику между ними в файл `ps_BatteryMonitor.ps1_report.txt`.

![ps_BatteryMonitor.ps1](manual/Screenshot_ps_BatteryMonitor.png)

### Управление статистикой аккумулятора во время заряда/разряда

Во время работы с аккумулятором можно использовать следующие сочетания горячих клавиш:

| Сочетание клавиш | Описание                                |
|------------------|-----------------------------------------|
| **Ctrl + R**     | Немедленный вывод статистики и сброс статистики. |
| **Ctrl + N**     | Сброс статистики.                      |


---

## Непрерывный сбор статистики работы аккумулятора ноутбука и вывод отчета раз в минуту в файл CSV
`ps_BatteryStatToCSV.ps1` - скрипт  
`ps_BatteryStatToCSV.cmd` - запуск скрипта

Отчет работы аккумулятора в файл CSV `ps_BatteryStatToCSV.ps1_report.csv` раз в минуту. Подходит для анализа в электронных таблицах (Excel, Calc и т.д.). Вывод в консоль важных событий: заряд, разряд, изменение емкости.

![ps_BatteryStatToCSV.ps1](manual/Screenshot_ps_BatteryStatToCSV.png)


---

## Использование

Для запуска скриптов установите политику исполнения:

```PowerShell
Set-ExecutionPolicy -ExecutionPolicy RemoteSigned
```

---


## Пример использования модуля

### `ps_BatteryStat\ps_BatteryStat.psm1` - Модуль сбора информации об аккумуляторе ноутбука

Функция `Get-BatInfo` возвращает объект `$BatStatistic`.

#### Get-BatInfo -> pscustomobject

| Name                     | Type     | Desc                                               |
|--------------------------|----------|----------------------------------------------------|
| Info                     | Property | @{UniqueID, DesignedCapacity, FullChargedCapacity} |
| EstimatedChargeRemaining | Property | % percent                                          |
| EstimatedRunTime         | Property | minutes                                            |
| BatteryStatus            | Property | 1 - Battery Power, 2 - AC Power                    |
| DesignVoltage            | Property | millivolts                                         |
| ChargeRate               | Property | milliwatts                                         |
| DischargeRate            | Property | milliwatts                                         |
| RemainingCapacity        | Property | mWh                                                |
| Voltage                  | Property | millivolts                                         |
| ChargeStat               | Property | @{avg, min, max, count}                            |
| DischargeStat            | Property | @{avg, min, max, count}                            |
| Update                   | Method   | обновить статистику ChargeStat, DischargeStat      |  
| Reset                    | Method   | обнулить статистику ChargeStat, DischargeStat      |

#### Пример использования

```PowerShell
Import-Module -Name $PSScriptRoot\ps_BatteryStat\ps_BatteryStat
$BatStat = Get-BatInfo
sleep 1
$BatStat.Update()
```

---

## References

- [WMI Win32_Battery](https://powershell.one/wmi/root/cimv2/win32_battery)
