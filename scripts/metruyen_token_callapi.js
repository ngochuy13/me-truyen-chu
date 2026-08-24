// page 1 "v2/booksc&fjFR!WXPDPPmTj*!np2E98TPw5GMN93S43WVZDnR9fcmf@g*RA*Zktzntmym"
// page 2 "v2/booksc&fjFR!WXPDPPmTj*!np2E98TPw5GMN93S43WVZDnR9fcmf@g*RA*Zktzns1fj"
// page 3 "v2/booksc&fjFR!WXPDPPmTj*!np2E98TPw5GMN93S43WVZDnR9fcmf@g*RA*Zktznuvh2"

// var e = "Zktzntmym";
// var i = "v2/books";
// var ra = "FE-MeTruyenChu";
// var v = {
//     jti: e,
//     iss: i,
//     sub: ra,
//     exp: Math.floor(Date.now() / 1e3) + 3600
// };
// return G.jws.JWS.sign("HS256", '{"alg":"HS256", "typ":"JWT"}', v, a);

// https://metruyencv.com/build/assets/app-fbebc4c7.js
// https://metruyencv.com/build/assets/vendor-87bda186.js


// 
fetch("https://backend.metruyencv.com/api/account?hash=1027586", {
  "headers": {
    "accept": "application/json, text/plain, */*",
    "accept-language": "vi,en-US;q=0.9,en;q=0.8",
    "authorization": "Bearer 7447192|Wdc8rd21klLemWDjgLfT12anKyfRH8Dna2lUZ7f5",
    "priority": "u=1, i",
    "sec-ch-ua": "\"Chromium\";v=\"148\", \"Google Chrome\";v=\"148\", \"Not/A)Brand\";v=\"99\"",
    "sec-ch-ua-mobile": "?0",
    "sec-ch-ua-platform": "\"Windows\"",
    "sec-fetch-dest": "empty",
    "sec-fetch-mode": "cors",
    "sec-fetch-site": "same-site",
    "x-app": "MeTruyenChu",
    "x-signature": "R8OWJRjJ0S0F0SM6fgUkTrr5bh6smwGDmH1cA1KkDgV7SLc5lgA+zm5I7f3XYhVqyLyOJcGnoQqM9fWEBfyzYC3fxP43g5vXT4fy+c3FvHc=",
    "Referer": "https://metruyencv.com/"
  },
  "body": null,
  "method": "GET"
});

// 
fetch("https://backend.metruyencv.com/api/readings?filter%5Bgender%5D=1&limit=15&page=1&user_id=1027586", {
  "headers": {
    "accept": "application/json, text/plain, */*",
    "accept-language": "vi,en-US;q=0.9,en;q=0.8",
    "authorization": "Bearer 7447192|Wdc8rd21klLemWDjgLfT12anKyfRH8Dna2lUZ7f5",
    "priority": "u=1, i",
    "sec-ch-ua": "\"Chromium\";v=\"148\", \"Google Chrome\";v=\"148\", \"Not/A)Brand\";v=\"99\"",
    "sec-ch-ua-mobile": "?0",
    "sec-ch-ua-platform": "\"Windows\"",
    "sec-fetch-dest": "empty",
    "sec-fetch-mode": "cors",
    "sec-fetch-site": "same-site",
    "x-app": "MeTruyenChu",
    "x-signature": "R8OWJRjJ0S0F0SM6fgUkTrr5bh6smwGDmH1cA1KkDgV7SLc5lgA+zm5I7f3XYhVqY5m72F8r5sXIfr3JHEcP8cYy2jwC8/8ZS/D7E+q9Yyc=",
    "Referer": "https://metruyencv.com/"
  },
  "body": null,
  "method": "GET"
});
