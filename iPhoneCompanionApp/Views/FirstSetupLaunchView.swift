// FirstLaunchSetupView.swift
// Wrapper view for first-launch setup flow

import SwiftUI

struct FirstLaunchSetupView: View {
    @ObservedObject var coordinator: SetupFlowCoordinator
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        Color.clear
            .onAppear {
                coordinator.startFreshSetup()
            }
            .sheet(item: $coordinator.activeSheet) { sheet in
                sheetView(for: sheet)
            }
    }
    
    @ViewBuilder
    private func sheetView(for sheet: SetupFlowCoordinator.SetupSheet) -> some View {
        switch sheet {
        case .district:
            DistrictSelectionView(
                onComplete: { coordinator.goToNextStep() },
                onBack: { coordinator.goToPreviousStep() },
                canGoBack: coordinator.canGoBack,
                canCancel: coordinator.canCancel,
                onCancel: { coordinator.cancelSetup() }
            )
            
        case .school:
            SchoolSelectionView(
                onComplete: { coordinator.goToNextStep() },
                onBack: { coordinator.goToPreviousStep() },
                canGoBack: coordinator.canGoBack,
                canCancel: coordinator.canCancel,
                onCancel: { coordinator.cancelSetup() }
            )
            
        case .campus:
            CampusSelectionView(
                onComplete: { coordinator.goToNextStep() },
                onBack: { coordinator.goToPreviousStep() },
                canGoBack: coordinator.canGoBack,
                canCancel: coordinator.canCancel,
                onCancel: { coordinator.cancelSetup() }
            )
            
        case .lunch:
            LunchSelectionView(
                onComplete: { coordinator.goToNextStep() },
                onBack: { coordinator.goToPreviousStep() },
                canGoBack: coordinator.canGoBack,
                canCancel: coordinator.canCancel,
                onCancel: { coordinator.cancelSetup() }
            )
            
        case .period:
            PeriodSelectionView(
                onPeriodsSelected: { _ in coordinator.goToNextStep() },
                onBack: { coordinator.goToPreviousStep() },
                canGoBack: coordinator.canGoBack,
                canCancel: coordinator.canCancel,
                onCancel: { coordinator.cancelSetup() }
            )
            
        case .location:
            LocationAssignmentView(
                onComplete: { coordinator.goToNextStep() },
                onBack: { coordinator.goToPreviousStep() },
                canGoBack: coordinator.canGoBack,
                canCancel: coordinator.canCancel,
                onCancel: { coordinator.cancelSetup() }
            )
        }
    }
}
