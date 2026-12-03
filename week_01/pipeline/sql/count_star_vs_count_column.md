# COUNT(*) vs COUNT(passenger_count)

## Question

Explain in two sentences why `COUNT(*)` and `COUNT(passenger_count)` return different numbers.

## Answer

COUNT(*) counts every trip in the table, but COUNT(passenger_count) skips any trip where the passenger count was never recorded (left empty, or NULL). Our table has 1,369,765 trips, and 98,352 of them have no passenger count, so the second number comes out lower at 1,271,413.