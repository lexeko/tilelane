import QtQml

QtObject {
    enum Precision {
        Minutes,
        Seconds
    }
    property int precision: 0
    property date date: new Date(2026, 11, 30, 12, 34, 0)
}
