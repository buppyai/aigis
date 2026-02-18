//
//  MainViewController.swift
//  AIGISSafari
//

import UIKit
import SafariServices

class MainViewController: UIViewController {
    
    // MARK: - UI Components
    
    private let scrollView = UIScrollView()
    private let contentView = UIView()
    
    private let headerView: UIView = {
        let view = UIView()
        view.backgroundColor = .systemIndigo
        view.layer.cornerRadius = 16
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()
    
    private let titleLabel: UILabel = {
        let label = UILabel()
        label.text = "🛡️ AIGIS"
        label.font = .systemFont(ofSize: 32, weight: .bold)
        label.textColor = .white
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private let subtitleLabel: UILabel = {
        let label = UILabel()
        label.text = "AI Guardian & Insight System"
        label.font = .systemFont(ofSize: 14, weight: .medium)
        label.textColor = .white.withAlphaComponent(0.9)
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private let statusCard: UIView = {
        let view = UIView()
        view.backgroundColor = .secondarySystemBackground
        view.layer.cornerRadius = 12
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()
    
    private let statusTitleLabel: UILabel = {
        let label = UILabel()
        label.text = "Extension Status"
        label.font = .systemFont(ofSize: 18, weight: .semibold)
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private let extensionStatusLabel: UILabel = {
        let label = UILabel()
        label.text = "Not Enabled"
        label.font = .systemFont(ofSize: 16)
        label.textColor = .systemRed
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private let openSettingsButton: UIButton = {
        let button = UIButton(type: .system)
        button.setTitle("Open Safari Settings", for: .normal)
        button.titleLabel?.font = .systemFont(ofSize: 16, weight: .semibold)
        button.backgroundColor = .systemIndigo
        button.setTitleColor(.white, for: .normal)
        button.layer.cornerRadius = 10
        button.translatesAutoresizingMaskIntoConstraints = false
        return button
    }()
    
    private let activityLogTitleLabel: UILabel = {
        let label = UILabel()
        label.text = "Recent Activity"
        label.font = .systemFont(ofSize: 18, weight: .semibold)
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private let activityLogTextView: UITextView = {
        let tv = UITextView()
        tv.isEditable = false
        tv.isSelectable = true
        tv.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        tv.backgroundColor = .systemBackground
        tv.layer.cornerRadius = 8
        tv.layer.borderWidth = 1
        tv.layer.borderColor = UIColor.separator.cgColor
        tv.textContainerInset = UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)
        tv.translatesAutoresizingMaskIntoConstraints = false
        return tv
    }()
    
    private let clearLogButton: UIButton = {
        let button = UIButton(type: .system)
        button.setTitle("Clear Log", for: .normal)
        button.translatesAutoresizingMaskIntoConstraints = false
        return button
    }()
    
    private let policyStackView: UIStackView = {
        let sv = UIStackView()
        sv.axis = .vertical
        sv.spacing = 12
        sv.translatesAutoresizingMaskIntoConstraints = false
        return sv
    }()
    
    // MARK: - Lifecycle
    
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupActions()
        updateExtensionStatus()
        loadActivityLog()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        updateExtensionStatus()
    }
    
    // MARK: - Setup
    
    private func setupUI() {
        view.backgroundColor = .systemBackground
        title = "AIGIS"
        
        view.addSubview(scrollView)
        scrollView.addSubview(contentView)
        
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        contentView.translatesAutoresizingMaskIntoConstraints = false
        
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            
            contentView.topAnchor.constraint(equalTo: scrollView.topAnchor),
            contentView.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor),
            contentView.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor),
            contentView.widthAnchor.constraint(equalTo: scrollView.widthAnchor)
        ])
        
        // Header
        contentView.addSubview(headerView)
        headerView.addSubview(titleLabel)
        headerView.addSubview(subtitleLabel)
        
        NSLayoutConstraint.activate([
            headerView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 16),
            headerView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            headerView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            headerView.heightAnchor.constraint(equalToConstant: 120),
            
            titleLabel.centerXAnchor.constraint(equalTo: headerView.centerXAnchor),
            titleLabel.centerYAnchor.constraint(equalTo: headerView.centerYAnchor, constant: -10),
            
            subtitleLabel.centerXAnchor.constraint(equalTo: headerView.centerXAnchor),
            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 4)
        ])
        
        // Status Card
        contentView.addSubview(statusCard)
        statusCard.addSubview(statusTitleLabel)
        statusCard.addSubview(extensionStatusLabel)
        statusCard.addSubview(openSettingsButton)
        
        NSLayoutConstraint.activate([
            statusCard.topAnchor.constraint(equalTo: headerView.bottomAnchor, constant: 16),
            statusCard.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            statusCard.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            
            statusTitleLabel.topAnchor.constraint(equalTo: statusCard.topAnchor, constant: 16),
            statusTitleLabel.leadingAnchor.constraint(equalTo: statusCard.leadingAnchor, constant: 16),
            
            extensionStatusLabel.topAnchor.constraint(equalTo: statusTitleLabel.bottomAnchor, constant: 8),
            extensionStatusLabel.leadingAnchor.constraint(equalTo: statusCard.leadingAnchor, constant: 16),
            
            openSettingsButton.topAnchor.constraint(equalTo: extensionStatusLabel.bottomAnchor, constant: 16),
            openSettingsButton.leadingAnchor.constraint(equalTo: statusCard.leadingAnchor, constant: 16),
            openSettingsButton.trailingAnchor.constraint(equalTo: statusCard.trailingAnchor, constant: -16),
            openSettingsButton.heightAnchor.constraint(equalToConstant: 44),
            openSettingsButton.bottomAnchor.constraint(equalTo: statusCard.bottomAnchor, constant: -16)
        ])
        
        // Policy Section
        setupPolicySection()
        
        // Activity Log
        contentView.addSubview(activityLogTitleLabel)
        contentView.addSubview(clearLogButton)
        contentView.addSubview(activityLogTextView)
        
        NSLayoutConstraint.activate([
            activityLogTitleLabel.topAnchor.constraint(equalTo: policyStackView.bottomAnchor, constant: 24),
            activityLogTitleLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            
            clearLogButton.centerYAnchor.constraint(equalTo: activityLogTitleLabel.centerYAnchor),
            clearLogButton.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            
            activityLogTextView.topAnchor.constraint(equalTo: activityLogTitleLabel.bottomAnchor, constant: 8),
            activityLogTextView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            activityLogTextView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            activityLogTextView.heightAnchor.constraint(equalToConstant: 200),
            activityLogTextView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -16)
        ])
    }
    
    private func setupPolicySection() {
        let policyCard = UIView()
        policyCard.backgroundColor = .secondarySystemBackground
        policyCard.layer.cornerRadius = 12
        policyCard.translatesAutoresizingMaskIntoConstraints = false
        
        let policyTitle = UILabel()
        policyTitle.text = "Blocking Policy"
        policyTitle.font = .systemFont(ofSize: 18, weight: .semibold)
        policyTitle.translatesAutoresizingMaskIntoConstraints = false
        
        contentView.addSubview(policyCard)
        policyCard.addSubview(policyTitle)
        policyCard.addSubview(policyStackView)
        
        // Add policy toggles
        addPolicyToggle(title: "Block AI Content", key: "blockMode")
        addPolicyToggle(title: "Monitor Conversations", key: "monitorMode")
        addPolicyToggle(title: "Intercept API Calls", key: "apiMode")
        
        NSLayoutConstraint.activate([
            policyCard.topAnchor.constraint(equalTo: statusCard.bottomAnchor, constant: 16),
            policyCard.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            policyCard.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            
            policyTitle.topAnchor.constraint(equalTo: policyCard.topAnchor, constant: 16),
            policyTitle.leadingAnchor.constraint(equalTo: policyCard.leadingAnchor, constant: 16),
            
            policyStackView.topAnchor.constraint(equalTo: policyTitle.bottomAnchor, constant: 12),
            policyStackView.leadingAnchor.constraint(equalTo: policyCard.leadingAnchor, constant: 16),
            policyStackView.trailingAnchor.constraint(equalTo: policyCard.trailingAnchor, constant: -16),
            policyStackView.bottomAnchor.constraint(equalTo: policyCard.bottomAnchor, constant: -16)
        ])
    }
    
    private func addPolicyToggle(title: String, key: String) {
        let container = UIView()
        container.translatesAutoresizingMaskIntoConstraints = false
        
        let label = UILabel()
        label.text = title
        label.font = .systemFont(ofSize: 16)
        label.translatesAutoresizingMaskIntoConstraints = false
        
        let toggle = UISwitch()
        toggle.tag = key.hashValue
        toggle.isOn = AIGISPolicyManager.shared.getValue(for: key) ?? false
        toggle.addTarget(self, action: #selector(policyToggleChanged(_:)), for: .valueChanged)
        toggle.translatesAutoresizingMaskIntoConstraints = false
        
        container.addSubview(label)
        container.addSubview(toggle)
        
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            label.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            
            toggle.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            toggle.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            toggle.leadingAnchor.constraint(greaterThanOrEqualTo: label.trailingAnchor, constant: 16),
            
            container.heightAnchor.constraint(equalToConstant: 44)
        ])
        
        policyStackView.addArrangedSubview(container)
    }
    
    private func setupActions() {
        openSettingsButton.addTarget(self, action: #selector(openSafariSettings), for: .touchUpInside)
        clearLogButton.addTarget(self, action: #selector(clearActivityLog), for: .touchUpInside)
        
        // Listen for log updates
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(loadActivityLog),
            name: .aigisEventReceived,
            object: nil
        )
    }
    
    // MARK: - Actions
    
    @objc private func openSafariSettings() {
        guard let settingsURL = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(settingsURL)
    }
    
    @objc private func policyToggleChanged(_ sender: UISwitch) {
        // Find the key based on the toggle's tag
        let keys = ["blockMode", "monitorMode", "apiMode"]
        if let key = keys.first(where: { $0.hashValue == sender.tag }) {
            AIGISPolicyManager.shared.setValue(sender.isOn, for: key)
            
            // Notify extension
            NotificationCenter.default.post(
                name: .aigisPolicyUpdated,
                object: ["key": key, "value": sender.isOn]
            )
        }
    }
    
    @objc private func clearActivityLog() {
        AIGISLogger.shared.clearLog()
        activityLogTextView.text = "Log cleared.\n"
    }
    
    @objc private func loadActivityLog() {
        DispatchQueue.main.async {
            self.activityLogTextView.text = AIGISLogger.shared.getRecentLogs()
            // Scroll to bottom
            let bottom = NSMakeRange(self.activityLogTextView.text.count - 1, 1)
            self.activityLogTextView.scrollRangeToVisible(bottom)
        }
    }
    
    private func updateExtensionStatus() {
        SFSafariApplication.getStateOfSafariExtension(withIdentifier: AIGISConstants.extensionBundleIdentifier) { [weak self] state, error in
            DispatchQueue.main.async {
                if let state = state {
                    if state.isEnabled {
                        self?.extensionStatusLabel.text = "Enabled"
                        self?.extensionStatusLabel.textColor = .systemGreen
                    } else {
                        self?.extensionStatusLabel.text = "Disabled - Please enable in Safari Settings"
                        self?.extensionStatusLabel.textColor = .systemRed
                    }
                } else {
                    self?.extensionStatusLabel.text = "Error checking status"
                    self?.extensionStatusLabel.textColor = .systemOrange
                }
            }
        }
    }
}