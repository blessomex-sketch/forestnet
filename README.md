ForestNet is a decentralized forest monitoring system that leverages satellite data and blockchain technology to detect, track, and prevent illegal logging activities. The system provides transparent, immutable records of forest changes and enables community-based forest protection.

## 🎯 Project Overview

ForestNet uses satellite imagery analysis to monitor forest coverage in real-time. When deforestation is detected, the system creates immutable alerts on the blockchain, enabling rapid response from authorities and conservation organizations.

### Key Features

- **Satellite Data Integration**: Process and store satellite imagery analysis results
- **Real-time Deforestation Alerts**: Automated detection and alerting system
- **Location-based Monitoring**: Track specific forest regions with GPS coordinates
- **Verification System**: Community and authority verification of logging incidents
- **Incentive Mechanism**: Reward system for accurate reporting and verification
- **Transparent Reporting**: Public access to all forest monitoring data

## 🏗️ System Architecture

The ForestNet smart contract manages:

1. **Forest Regions**: Registration and monitoring of specific forest areas
2. **Satellite Data**: Storage of periodic satellite analysis results
3. **Deforestation Alerts**: Automated alerts when forest loss is detected
4. **Verification Process**: Multi-party verification of logging incidents
5. **Reporter Incentives**: STX rewards for accurate monitoring
6. **Public Access**: Transparent access to all forest data

## 📊 Core Functionality

### Forest Region Management
- Register new forest monitoring regions
- Update region metadata and boundaries
- Track region health status over time

### Satellite Data Processing
- Store satellite imagery analysis results
- Calculate forest coverage percentages
- Detect significant changes in forest coverage

### Alert System
- Generate automatic alerts for deforestation events
- Track alert severity levels
- Maintain alert resolution status

### Verification & Rewards
- Enable community verification of alerts
- Reward accurate reporting with STX tokens
- Penalize false reporting to maintain system integrity

## 🚀 Getting Started

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js and npm
- Basic understanding of Clarity smart contracts

### Installation

1. Clone the repository
```bash
git clone <repository-url>
cd forestnet
```

2. Install dependencies
```bash
npm install
```

3. Check contract syntax
```bash
clarinet check
```

4. Run tests
```bash
clarinet test
```

## 📝 Smart Contract Details

The main contract `forest-monitoring.clar` implements:

- **Data Maps**: Store forest regions, satellite data, and alerts
- **Public Functions**: Region registration, data submission, verification
- **Read-only Functions**: Query forest status, alert history, region data
- **Error Handling**: Comprehensive error codes for all operations
- **Access Control**: Role-based permissions for different user types

## 🔧 Usage Examples

### Register a Forest Region
```clarity
(register-forest-region 
    u1001 
    {latitude: 45123456, longitude: -73456789} 
    u10000 
    "Amazon Rainforest Sector A")
```

### Submit Satellite Data
```clarity
(submit-satellite-data 
    u1001 
    u95 
    u1640000000 
    "ipfs://Qm...")
```

### Verify Deforestation Alert
```clarity
(verify-alert u5001 true)
```

## 🌍 Environmental Impact

ForestNet contributes to global forest conservation by:

- Providing early warning systems for deforestation
- Enabling rapid response to illegal logging
- Creating transparent, tamper-proof forest monitoring records
- Incentivizing community participation in forest protection
- Supporting evidence-based conservation efforts

## 🛡️ Security Features

- Input validation for all user data
- Access control for sensitive operations
- Protection against common smart contract vulnerabilities
- Immutable audit trail of all forest monitoring activities

## 📄 License

This project is licensed under the MIT License - see the LICENSE file for details.

## 🤝 Contributing

We welcome contributions to ForestNet! Please read our contributing guidelines and submit pull requests for any improvements.

## 🔗 Links

- [Stacks Blockchain](https://www.stacks.co/)
- [Clarity Language Reference](https://docs.stacks.co/clarity)
- [Clarinet Documentation](https://docs.hiro.so/clarinet)

---

**ForestNet** - Protecting our forests through blockchain technology 🌳