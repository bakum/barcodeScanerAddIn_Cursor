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

#ifndef SAMPLEADDIN_H
#define SAMPLEADDIN_H

#include "serialstream.h"
//#include "TimeoutSerial.h"

#include <boost/algorithm/string.hpp>
#include "boost/beast/core/detail/base64.hpp"
#include <boost/thread.hpp>

#include <sstream>
#include <vector>
#include <stdexcept>
#include <ctime>
#include <algorithm>



#include "Component.h"

#ifndef BARCODESCANERADDIN_VERSION
#define BARCODESCANERADDIN_VERSION "0.0.0-dev"
#endif


class BarcodeScaner final : public Component {
public:
    enum StateError {
        eSuccess = 0,
        eFailed = 301
    };

    enum DeviceStatus {
        off,
        on
    };
    const char *Version = BARCODESCANERADDIN_VERSION;
    const char* INFO = u8"Copyright by Bakum Viacheslav - ##";

    BarcodeScaner();
    ~BarcodeScaner();
    variant_t Connect(const variant_t& str, const variant_t& str1);
    variant_t GetVersionNumber();
    variant_t GetBorrow(const variant_t& flag);
    void run();
    variant_t StartServer();
    variant_t StopServer();
    variant_t GetEventName();

private:
    std::string Base64Encode(const std::string&);
    std::string extensionName() override;

    std::shared_ptr<variant_t> sample_property;

    int Port;
    int BaudRate;
    int DataBits;
    int StopBit;
    char StopSymbol;
    char StartSymbol;
    int timeout;
    std::string readSerial(SerialStream&);

    int dataReady;

    DeviceStatus deviceStatus;
    std::string deviceName;
    std::string deviceId;

    SerialOptions options;
    SerialStream* serialPort;
    std::string lastError;
    StateError errorCode;
    boost::thread* serial_thread;
    std::vector<std::string> splitStr(const std::string stdToSplit, const char& delimeter) {
        std::istringstream iss {stdToSplit};
        std::vector<std::string> c;
        for (std::string part{}; std::getline(iss, part, delimeter); c.push_back(part))
            ;
        return c;
    }
};

#endif //SAMPLEADDIN_H
