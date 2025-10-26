# VietQR Specification

## Overview

VietQR is a standardized QR code format for bank transfers in Vietnam, developed by the State Bank of Vietnam and Vietnam Banks Association. It enables quick and secure payments via QR codes.

## VietQR Format

VietQR follows the EMVCo QR Code Specification with Vietnam-specific extensions.

### QR Code Structure

```mermaid
graph LR
    A[VietQR Code] --> B[Consumer Presented Mode]
    A --> C[Merchant Presented Mode]
    
    B --> B1[Dynamic QR]
    B --> B2[Static QR]
    
    C --> C1[With Amount]
    C --> C2[Without Amount]
```

## Data Fields

### Required Fields

| Field ID | Field Name                   | Description           | Format |
| -------- | ---------------------------- | --------------------- | ------ |
| 00       | Payload Format Indicator     | Always "01"           | N2     |
| 01       | Point of Initiation Method   | 11=static, 12=dynamic | N2     |
| 38       | Consumer Account Information | Bank info and account | ans    |
| 51       | Transaction Currency         | 704 (VND)             | N3     |
| 58       | Country Code                 | "VN"                  | ans2   |
| 63       | CRC                          | Checksum              | ans4   |

### Optional Fields

| Field ID | Field Name             | Description          |
| -------- | ---------------------- | -------------------- |
| 52       | Merchant Category Code | MCC code             |
| 53       | Transaction Currency   | VND (704)            |
| 54       | Transaction Amount     | Payment amount       |
| 59       | Merchant Name          | Beneficiary name     |
| 60       | Merchant City          | City name            |
| 62       | Additional Data        | Purpose, description |

## Consumer Account Information (Field 38)

```
38: Consumer Account Information
├── 00: GUID (Bank identifier)
├── 01: Beneficiary ID (Bank code + Account number)
└── 02: Service Code (QRIBFTTA for transfer)
```

### Example Structure

```
38[Bank Info]
  00 08 A000000727  // GUID for Napas
  01 22 970415123456789012  // Bank code (6) + Account (16)
  02 10 QRIBFTTA  // Service code
```

## Bank Codes

Major Vietnamese banks:

| Bank        | Code   | Full Name                                 |
| ----------- | ------ | ----------------------------------------- |
| Vietcombank | 970436 | Ngan hang TMCP Ngoai thuong Viet Nam      |
| VietinBank  | 970415 | Ngan hang TMCP Cong thuong Viet Nam       |
| BIDV        | 970418 | Ngan hang TMCP Dau tu va Phat trien VN    |
| Agribank    | 970405 | Ngan hang Nong nghiep va Phat trien NN VN |
| Techcombank | 970407 | Ngan hang TMCP Ky thuong Viet Nam         |
| ACB         | 970416 | Ngan hang TMCP A Chau                     |
| Sacombank   | 970403 | Ngan hang TMCP Sai Gon Thuong tin         |
| VPBank      | 970432 | Ngan hang TMCP Viet Nam Thinh Vuong       |
| MBBank      | 970422 | Ngan hang TMCP Quan doi                   |
| TPBank      | 970423 | Ngan hang TMCP Tien Phong                 |

## QR Code Generation

### Using Go

```go
import (
    "fmt"
    "github.com/skip2/go-qrcode"
)

type VietQRData struct {
    BankCode    string
    AccountNo   string
    AccountName string
    Amount      int64   // Optional
    Description string  // Optional
}

func GenerateVietQR(data VietQRData) ([]byte, error) {
    // Build VietQR string
    qrString := buildVietQRString(data)
    
    // Generate QR code
    png, err := qrcode.Encode(qrString, qrcode.Medium, 256)
    if err != nil {
        return nil, err
    }
    
    return png, nil
}

func buildVietQRString(data VietQRData) string {
    // Simplified VietQR format
    // Field 00: Payload Format Indicator
    payload := "000201"
    
    // Field 01: Point of Initiation Method (12 = dynamic)
    if data.Amount > 0 {
        payload += "010212"
    } else {
        payload += "010211" // Static
    }
    
    // Field 38: Consumer Account Information
    beneficiaryID := data.BankCode + data.AccountNo
    field38 := buildField("00", "A000000727") +  // GUID
              buildField("01", beneficiaryID) +    // Account
              buildField("02", "QRIBFTTA")         // Service
    
    payload += buildField("38", field38)
    
    // Field 53: Transaction Currency (VND)
    payload += "5303704"
    
    // Field 54: Transaction Amount (optional)
    if data.Amount > 0 {
        amountStr := fmt.Sprintf("%.0f", float64(data.Amount))
        payload += buildField("54", amountStr)
    }
    
    // Field 58: Country Code
    payload += "5802VN"
    
    // Field 59: Beneficiary Name
    if data.AccountName != "" {
        payload += buildField("59", data.AccountName)
    }
    
    // Field 62: Additional Data (Purpose)
    if data.Description != "" {
        field62 := buildField("08", data.Description) // Bill Number
        payload += buildField("62", field62)
    }
    
    // Field 63: CRC (last 4 chars)
    crc := calculateCRC16(payload + "6304")
    payload += "6304" + crc
    
    return payload
}

func buildField(id, value string) string {
    length := fmt.Sprintf("%02d", len(value))
    return id + length + value
}

func calculateCRC16(data string) string {
    // CRC-16-CCITT implementation
    crc := uint16(0xFFFF)
    polynomial := uint16(0x1021)
    
    for i := 0; i < len(data); i++ {
        crc ^= uint16(data[i]) << 8
        for j := 0; j < 8; j++ {
            if (crc & 0x8000) != 0 {
                crc = (crc << 1) ^ polynomial
            } else {
                crc <<= 1
            }
        }
    }
    
    return fmt.Sprintf("%04X", crc&0xFFFF)
}
```

## QR Code Parsing

```go
func ParseVietQR(qrString string) (*VietQRData, error) {
    data := &VietQRData{}
    pos := 0
    
    for pos < len(qrString)-4 {
        if pos+4 > len(qrString) {
            break
        }
        
        id := qrString[pos : pos+2]
        length, _ := strconv.Atoi(qrString[pos+2 : pos+4])
        pos += 4
        
        if pos+length > len(qrString) {
            break
        }
        
        value := qrString[pos : pos+length]
        pos += length
        
        switch id {
        case "38": // Consumer Account Info
            parseField38(value, data)
        case "54": // Amount
            data.Amount, _ = strconv.ParseInt(value, 10, 64)
        case "59": // Account Name
            data.AccountName = value
        case "62": // Additional Data
            parseField62(value, data)
        }
    }
    
    return data, nil
}
```

## Integration with Payment Providers

### VNPay QR Code

```go
func GenerateVNPayQR(paymentURL string) ([]byte, error) {
    // Generate QR code from VNPay payment URL
    return qrcode.Encode(paymentURL, qrcode.Medium, 256)
}
```

### ZaloPay QR Code

```go
func GenerateZaloPayQR(orderCode string) ([]byte, error) {
    // ZaloPay QR format
    qrData := fmt.Sprintf("zalopa://pay?order=%s", orderCode)
    return qrcode.Encode(qrData, qrcode.Medium, 256)
}
```

## Display Recommendations

### QR Code Size

- **Minimum**: 200x200 pixels
- **Recommended**: 256x256 or 512x512 pixels
- **Print**: 300 DPI for best quality

### Error Correction Level

Use **Medium (M)** or **High (H)** for payment QR codes:
- Medium: 15% recovery
- High: 30% recovery

### Display Format

```go
// PNG format
png, err := qrcode.Encode(data, qrcode.Medium, 256)

// Save to file
qrcode.WriteFile(data, qrcode.Medium, 256, "qr.png")

// Base64 for web display
base64Image := base64.StdEncoding.EncodeToString(png)
dataURL := "data:image/png;base64," + base64Image
```

## Security Considerations

1. **Validate QR Data**: Always validate parsed QR data
2. **Amount Verification**: Cross-check amount with transaction
3. **Bank Code Validation**: Verify bank code exists
4. **Account Format**: Validate account number format
5. **Expiration**: Set QR code expiration for dynamic codes
6. **One-Time Use**: Dynamic QR codes should be single-use

## Testing

### Test QR Generation

```go
func TestVietQRGeneration(t *testing.T) {
    data := VietQRData{
        BankCode:    "970415",
        AccountNo:   "1234567890123456",
        AccountName: "NGUYEN VAN A",
        Amount:      100000,
        Description: "Payment for order #12345",
    }
    
    qr, err := GenerateVietQR(data)
    assert.NoError(t, err)
    assert.NotNil(t, qr)
    
    // Verify QR can be decoded
    parsedData, err := ParseVietQR(buildVietQRString(data))
    assert.NoError(t, err)
    assert.Equal(t, data.BankCode, parsedData.BankCode)
}
```

### Validate with Banking App

1. Generate QR code
2. Scan with banking app (VietinBank, Vietcombank, etc.)
3. Verify all fields display correctly
4. Confirm amount and description

## Best Practices

1. **Dynamic vs Static**: Use dynamic QR with amount for one-time payments
2. **Description**: Include order ID or invoice number
3. **Expiration**: Set expiration time for dynamic QR codes
4. **Responsive Display**: Scale QR based on device screen
5. **Fallback**: Provide manual transfer option
6. **Receipt**: Generate receipt after successful payment
7. **Monitoring**: Track QR code usage and success rate

## Error Handling

```go
type VietQRError struct {
    Code    string
    Message string
}

const (
    ErrInvalidBankCode = "invalid_bank_code"
    ErrInvalidAccount  = "invalid_account_number"
    ErrInvalidAmount   = "invalid_amount"
    ErrQRGeneration    = "qr_generation_failed"
)
```

## Resources

- [VietQR Specification](https://www.vietqr.net/)
- [EMVCo QR Code Specification](https://www.emvco.com/emv-technologies/qrcodes/)
- [Napas Documentation](https://www.napas.com.vn/)
- [State Bank of Vietnam Guidelines](https://www.sbv.gov.vn/)

