import qrcode from "qrcode-terminal";

export function qrToAscii(qr: string): Promise<string> {
  return new Promise((resolve) => {
    qrcode.generate(qr, { small: true }, (ascii: string) => resolve(ascii));
  });
}
