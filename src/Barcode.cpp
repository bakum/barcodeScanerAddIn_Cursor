/*
 *  Modern Native AddIn
 *  Copyright (C) 2018  Infactum
 *
 *  This program is free software: you can redistribute it and/or modify
 *  it under the terms of the GNU Affero General Public License as
 *  published by the Free Software Foundation, either version 3 of the
 *  License, or (at your option) any later version.
 *
 *  This program is distributed in the hope that it will be useful,
 *  but WITHOUT ANY WARRANTY; without even the implied warranty of
 *  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 *  GNU Affero General Public License for more details.
 *
 *  You should have received a copy of the GNU Affero General Public License
 *  along with this program.  If not, see <https://www.gnu.org/licenses/>.
 *
 */


#include "Barcode.h"
using namespace boost::posix_time;

void BarcodeScaner::run()
{
    serialPort = new SerialStream(options);
	//SerialStream serial(options);
    serialPort->exceptions(std::ios::badbit | std::ios::failbit); //Important!
    //TimeoutSerial serial("COM" + std::to_string(Port), BaudRate);
    //serial.setTimeout(seconds(timeout));

	while (deviceStatus == on) {
		try {
            boost::this_thread::interruption_point();
            //boost::this_thread::sleep_for(boost::chrono::milliseconds(100));
			std::string recieved = readSerial(*serialPort);
            //serial >> recieved;
            //std::vector<std::string> buffer = splitStr(recieved, StopSymbol);

            //if (recieved == buffer[0]) continue;
            //std::getline(serial, recieved, StopSymbol);
            boost::replace_all(recieved, "\n", "");
			
            if (dataReady)
            {
                std::string for_sending = deviceName;
                //for_sending.erase(std::remove(for_sending.begin(), for_sending.end(), '\0'), for_sending.end());
                bool r = ExternalEvent(deviceId, for_sending, recieved);
            }
            //std::flush(serial);
            //serial.clear();
            //serial.ignore(INT_MAX, '\n');
            lastError = u8"Ok";
            errorCode = eSuccess;
		}
		catch (TimeoutException&) {
            lastError = u8"Timeout occurred";
            errorCode = eFailed;
            serialPort->clear(); //Don't forget to clear error flags after a timeout
		}
        catch (StopException&) {
            lastError = u8"Thread terminated";
            errorCode = eFailed;
            deviceStatus = off;
            break;
        }
        catch (boost::thread_interrupted&) {
            serialPort->clear();
            errorCode = eFailed;
            deviceStatus = off;
            lastError = u8"Thread interrupted by user request";
            break;
        }
        catch (std::exception& e) {
            serialPort->clear();
            errorCode = eFailed;
            deviceStatus = off;
            lastError = e.what();
            break;
        }
	}

    if (serialPort != nullptr)
    {
        delete serialPort;
        serialPort = nullptr;
    }
}

variant_t BarcodeScaner::StartServer()
{
    int res = 1;
    if (serial_thread == nullptr) {       
        serial_thread = new boost::thread(&BarcodeScaner::run, this);
        res = 0;
    }
    return res;
}

variant_t BarcodeScaner::StopServer()
{
    int res = 1;
    if (serial_thread != nullptr && serial_thread->joinable()) {      
        serial_thread->interrupt();
        if (serialPort != nullptr)
            serialPort->component()->stopSerial();
        serial_thread->join();
        if (!serial_thread->joinable()) {
            delete serial_thread;
            serial_thread = nullptr;
        }
        res = 0;
    }
    return res;
}

variant_t BarcodeScaner::GetEventName()
{
    return deviceName;
}

std::string BarcodeScaner::Base64Encode(const std::string& new_str)
{    
    char* dest = new char[(int)new_str.size() * 2];
    size_t sz = boost::beast::detail::base64::encode(dest, new_str.c_str(), (size_t)new_str.size());
    std::string base64str(dest, sz);
    if (dest != nullptr)
        delete[] dest;
    return base64str;
}

std::string BarcodeScaner::extensionName() {
    return "BarcodeScaner";
}

std::string BarcodeScaner::readSerial(SerialStream& serial)
{
    size_t len = 256;
    char* buffer = new char[len];
    size_t counter;
    for (counter = 0; counter < len; counter++) {
        char st;
        serial.get(st);
        if (st == StopSymbol) 
        {
            //buffer[counter] = st;
            break;
        }
        buffer[counter] = st;
    }
    std::string result(buffer, counter);
    if (buffer != nullptr) delete[] buffer;

    return result;
}

BarcodeScaner::BarcodeScaner() {
    AddProperty(L"LastError", L"ПоследняяОшибка", [&]() {
        return std::make_shared<variant_t>(std::move(lastError));
        });
    AddProperty(L"ErrorCode", L"КодОшибки", [&]() {
        return std::make_shared<variant_t>(std::move(static_cast<int>(errorCode)));
        });
    // Full featured property registration example
    AddProperty(L"Version", L"НомерВерсии", [&]() {
        auto s = std::string(Version);
        return std::make_shared<variant_t>(std::move(s));
    });
    AddProperty(L"About", L"Инфо", [&]() {
        auto s = std::string(INFO);
        time_t ttime = time(0);
        tm* local_time = localtime(&ttime);
        std::stringstream ss;
        ss << 1900 + local_time->tm_year;

        boost::replace_all(s, "##", ss.str());
        return std::make_shared<variant_t>(std::move(s));
    });
    AddProperty(L"DataReady", L"ПосылкаДанных", [&]() {
        return std::make_shared<variant_t>(std::move(dataReady));
        }, [&](variant_t&& data) {
            if (std::holds_alternative<int>(data)) {
                dataReady = std::get<int>(data);
            }
    });
    AddProperty(L"Port", L"Порт", [&]() {
        return std::make_shared<variant_t>(std::move(Port));
        }, [&](variant_t&& data) {
            if (std::holds_alternative<int>(data)) {
               Port = std::get<int>(data);
               options.setDevice("COM" + std::to_string(Port));
        }
    });
    AddProperty(L"Baud", L"Скорость", [&]() {
        return std::make_shared<variant_t>(std::move(BaudRate));
        }, [&](variant_t&& data) {
            if (std::holds_alternative<int>(data)) {
                BaudRate = std::get<int>(data);
                options.setBaudrate(BaudRate);
        }
    });
    AddProperty(L"Datasize", L"БитДанных", [&]() {
        return std::make_shared<variant_t>(std::move(DataBits));
        }, [&](variant_t&& data) {
           if (std::holds_alternative<int>(data)) {
               DataBits = std::get<int>(data);
               options.setCsize(DataBits);
        }
    });
    AddProperty(L"StopBit", L"СтопБит", [&]() {
        return std::make_shared<variant_t>(std::move(StopBit));
        }, [&](variant_t&& data) {
           if (std::holds_alternative<int>(data)) {
               StopBit = std::get<int>(data);
               options.setStopBits(static_cast<SerialOptions::StopBits>(StopBit));
        }
    });
    AddProperty(L"StopSymbol", L"СуффиксСтрока", [&]() {
        return std::make_shared<variant_t>(std::move((int)StopSymbol));
        }, [&](variant_t&& data) {
           if (std::holds_alternative<int>(data)) {
               StopSymbol = (char)std::get<int>(data);
        }
    });
    AddProperty(L"StartSymbol", L"ПрефиксСтрока", [&]() {
        return std::make_shared<variant_t>(std::move((int)StartSymbol));
        }, [&](variant_t&& data) {
            if (std::holds_alternative<int>(data)) {
                StartSymbol = (char)std::get<int>(data);
        }
    });
    AddProperty(L"Timeout", L"Таймаут", [&]() {
        return std::make_shared<variant_t>(std::move(timeout));
        }, [&](variant_t&& data) {
            if (std::holds_alternative<int>(data)) {
                timeout = std::get<int>(data);
                options.setTimeout(seconds(timeout));
        }
    });
    AddProperty(L"EventName", L"ИмяСобытия", [&]() {
        std::string dn = deviceName;
        auto s = std::make_shared<variant_t>(std::move(dn));
        return s;
        }, [&](variant_t&& data) {
            if (std::holds_alternative<std::string>(data)) {
                //if(!std::get<std::string>(data).empty())
                    this->deviceName = std::get<std::string>(data); 
                    deviceName.erase(std::remove(deviceName.begin(), deviceName.end(), '\0'), deviceName.end());
        }
    });
    AddProperty(L"DeviceIsOn", L"УстройствоВключено", [&]() {
        return std::make_shared<variant_t>(std::move(static_cast<int>(deviceStatus)));
        }, [&](variant_t&& data) {
            if (std::holds_alternative<int>(data)) {
                deviceStatus = static_cast<DeviceStatus>(std::get<int>(data));
            }
    });
    //AddProperty(L"ID", L"ID", [&]() {
    //    return std::make_shared<variant_t>(std::move(deviceId));
    //    }, [&](variant_t&& data) {
    //        if (std::holds_alternative<std::string>(data)) {
    //            deviceId = std::get<std::string>(data);
    //        }
    //});
    AddMethod(L"Connect",           L"Подсоединить",            this, &BarcodeScaner::Connect);
    AddMethod(L"GetVersionNumber",  L"ПолучитьНомерВерсии",     this, &BarcodeScaner::GetVersionNumber);
    AddMethod(L"Borrow",            L"Занять",                  this, &BarcodeScaner::GetBorrow);
    AddMethod(L"StartListener",     L"ЗапуститьПрослушивание",  this, &BarcodeScaner::StartServer);
    AddMethod(L"StopListener",      L"ОстановитьПрослушивание", this, &BarcodeScaner::StopServer);
    AddMethod(L"GetEventName",      L"ПолучитьИмяСобытия",      this, &BarcodeScaner::GetEventName);
    deviceStatus = off;
    serial_thread = nullptr;
    lastError = u8"Ok";
    errorCode = eSuccess;
    serialPort = nullptr;
    dataReady = 0;
}

BarcodeScaner::~BarcodeScaner()
{
    if (serial_thread != nullptr)
    {
        if (serial_thread->joinable())
            StopServer();
        if (serial_thread != nullptr)
            delete serial_thread;
    }
    if (serialPort != nullptr) 
        delete serialPort;
}

variant_t BarcodeScaner::Connect(const variant_t& str, const variant_t& str1)
{
    int res = 1;
    if (std::holds_alternative<std::string>(str)) {
        deviceId = std::get<std::string>(str);
        std::string s = std::get<std::string>(str1);
        s.erase(std::remove(s.begin(), s.end(), '\0'), s.end());
        deviceName = s;
        res = 0;
    }
    return res;
}

variant_t BarcodeScaner::GetVersionNumber()
{
    return std::string(Version);
}

variant_t BarcodeScaner::GetBorrow(const variant_t& flag)
{
    int res = 1;
    lastError = u8"Ok";
    errorCode = eSuccess;
    if (std::holds_alternative<int>(flag)) {
        deviceStatus = static_cast<DeviceStatus>(std::get<int>(flag));
        try {
            SerialStream serial(options);
            res = 0;
        }
        catch (std::exception& e) {
            lastError = e.what();
            errorCode = eFailed;
            deviceStatus = off;
        }
    }
    return res;
}
