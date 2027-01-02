// Export local assembly and references for a selected function/data address set.
// @category Bloodline
import ghidra.app.script.GhidraScript;
import ghidra.program.model.address.Address;
import ghidra.program.model.listing.Function;
import ghidra.program.model.listing.Instruction;
import ghidra.program.model.listing.InstructionIterator;
import ghidra.program.model.symbol.Reference;
import ghidra.program.model.symbol.ReferenceIterator;
import java.io.BufferedWriter;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardOpenOption;

public class ExportCallContext extends GhidraScript {
    private String hex(byte[] bytes) {
        StringBuilder result = new StringBuilder();
        for (byte value : bytes) result.append(String.format("%02x ", value & 0xff));
        return result.toString().trim();
    }

    private void writeReferences(BufferedWriter writer, Address address) throws Exception {
        ReferenceIterator references = currentProgram.getReferenceManager().getReferencesTo(address);
        while (references.hasNext()) {
            Reference reference = references.next();
            Function caller = currentProgram.getFunctionManager().getFunctionContaining(reference.getFromAddress());
            writer.write("  XREF from " + reference.getFromAddress() + " type=" + reference.getReferenceType() +
                " function=" + (caller == null ? "<none>" : caller.getEntryPoint() + " " + caller.getName()) + "\n");
        }
    }

    @Override
    public void run() throws Exception {
        String[] args = getScriptArgs();
        if (args.length < 2) {
            printerr("Pass a new output path followed by one or more hexadecimal addresses.");
            return;
        }
        Path output = Path.of(args[0]);
        try (BufferedWriter writer = Files.newBufferedWriter(output,
                StandardOpenOption.CREATE_NEW, StandardOpenOption.WRITE)) {
            for (int index = 1; index < args.length; index++) {
                Address address = currentProgram.getAddressFactory().getDefaultAddressSpace().getAddress(args[index]);
                Function function = currentProgram.getFunctionManager().getFunctionAt(address);
                writer.write("TARGET " + address + "\n");
                if (function != null) {
                    writer.write("FUNCTION " + function.getEntryPoint() + " " + function.getName() +
                        " bodyBytes=" + function.getBody().getNumAddresses() + "\n");
                    writeReferences(writer, function.getEntryPoint());
                    InstructionIterator instructions = currentProgram.getListing().getInstructions(function.getBody(), true);
                    while (instructions.hasNext()) {
                        monitor.checkCancelled();
                        Instruction instruction = instructions.next();
                        writer.write("  " + instruction.getAddress() + "  " + hex(instruction.getBytes()) +
                            "  " + instruction + "\n");
                    }
                } else {
                    writer.write("DATA OR NON-ENTRY REFERENCE\n");
                    writeReferences(writer, address);
                }
                writer.write("\n");
            }
        }
        println("Call context exported to " + output);
    }
}
