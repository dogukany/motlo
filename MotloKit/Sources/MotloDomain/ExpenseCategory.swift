//
//  ExpenseCategory.swift
//  MotloDomain
//
//  What an expense was for. The concepts are English; local names such as
//  "Kasko" or "MTV" are translations in the app's String Catalog.
//

public enum ExpenseCategory: String, CaseIterable, Sendable {
    case fuel, maintenance, repair, insurance, tax, parking, other
}
